// Downloads for shared carts (emscripten --js-library): hand one file of the in-memory file system to the browser.
mergeInto(LibraryManager.library, {
  bs_web_download: function (pathPtr) {
    try {
      var path = UTF8ToString(pathPtr);
      var link = document.createElement('a');
      link.href = URL.createObjectURL(new Blob([FS.readFile(path)], { type: 'application/json' }));
      link.download = path.split('/').pop();
      document.body.appendChild(link);
      link.click();
      link.remove();
      return 1;
    } catch (e) {
      console.warn('download failed', e);
      return 0;
    }
  },
});
