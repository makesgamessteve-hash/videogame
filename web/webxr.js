// WebXR bridge (emscripten --js-library). Runs an immersive-vr session on the game's WebGL2
// context: each XR frame hands the eye views and controller state to C, which renders once per eye.
mergeInto(LibraryManager.library, {
  bs_xr_install: function () {
    var button = document.getElementById('vr-button');
    if (!button || !navigator.xr) return;
    navigator.xr.isSessionSupported('immersive-vr').then(function (ok) {
      if (!ok) return;
      button.style.display = 'block';
      button.onclick = function () { Module.bsXrStart(); };
    });
    Module.bsXrStart = function () {
      var gl = Module.canvas.getContext('webgl2');
      navigator.xr.requestSession('immersive-vr', { optionalFeatures: ['local-floor'] }).then(function (session) {
        return Promise.resolve(gl.makeXRCompatible && gl.makeXRCompatible()).then(function () {
          var layer = new XRWebGLLayer(session, gl, { antialias: false });
          session.updateRenderState({ baseLayer: layer });
          return session.requestReferenceSpace('local-floor').catch(function () {
            return session.requestReferenceSpace('local');
          }).then(function (space) {
            var buf = Module._malloc(2 * 36 * 4);
            var last = 0, live = true;
            Module._bs_xr_begin();
            session.addEventListener('end', function () { live = false; Module._free(buf); Module._bs_xr_end(); });
            function onFrame(time, frame) {
              if (!live) return;
              session.requestAnimationFrame(onFrame);
              if (!live) return; // the session may end inside requestAnimationFrame
              var pose = frame.getViewerPose(space);
              if (!pose) return;
              // controllers -> gamepad axes/buttons (left stick moves, right stick turns, trigger uses)
              var lx = 0, ly = 0, rx = 0, ry = 0, trig = 0, grip = 0, a = 0, b = 0;
              for (var i = 0; i < session.inputSources.length; i++) {
                var src = session.inputSources[i], gp = src.gamepad;
                if (!gp) continue;
                var ax = gp.axes.length >= 4 ? 2 : 0;
                if (src.handedness === 'left') { lx = gp.axes[ax] || 0; ly = gp.axes[ax + 1] || 0; }
                else { rx = gp.axes[ax] || 0; ry = gp.axes[ax + 1] || 0; a = gp.buttons[4] && gp.buttons[4].pressed ? 1 : 0;
                       b = gp.buttons[5] && gp.buttons[5].pressed ? 1 : 0; }
                if (gp.buttons[0] && gp.buttons[0].pressed) trig = 1;
                if (gp.buttons[1] && gp.buttons[1].pressed) grip = 1;
              }
              Module._bs_xr_input(lx, ly, rx, ry, trig, grip, a, b);
              var fb = layer.framebuffer, id = 0;
              if (fb) {
                if (!fb.name) { id = GL.getNewId(GL.framebuffers); fb.name = id; GL.framebuffers[id] = fb; }
                id = fb.name;
              }
              var n = Math.min(2, pose.views.length);
              for (var v = 0; v < n; v++) {
                var view = pose.views[v], vp = layer.getViewport(view), o = buf / 4 + v * 36;
                HEAPF32.set(view.transform.inverse.matrix, o);
                HEAPF32.set(view.projectionMatrix, o + 16);
                HEAPF32.set([vp.x, vp.y, vp.width, vp.height], o + 32);
              }
              Module._bs_xr_frame(id, n, buf, (time - (last || time)) / 1000);
              last = time;
            }
            session.requestAnimationFrame(onFrame);
          });
        });
      }).catch(function (e) { console.warn('WebXR session failed', e); });
    };
  },
});
