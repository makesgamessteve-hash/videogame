#ifndef BS_GL_H
#define BS_GL_H
/* OpenGL access. Web: GLES3 headers link directly. Desktop: functions are loaded at runtime
   through SDL so no GL import library is needed. */
#ifdef __EMSCRIPTEN__
#include <GLES3/gl3.h>
#define bs_gl_load() 1
#else
#include <SDL3/SDL_opengl.h>

#define BS_GL_FUNCS(X) \
    X(void, glClear, (GLbitfield)) \
    X(void, glClearColor, (GLfloat, GLfloat, GLfloat, GLfloat)) \
    X(void, glViewport, (GLint, GLint, GLsizei, GLsizei)) \
    X(void, glScissor, (GLint, GLint, GLsizei, GLsizei)) \
    X(void, glEnable, (GLenum)) \
    X(void, glDisable, (GLenum)) \
    X(void, glDepthFunc, (GLenum)) \
    X(void, glDepthMask, (GLboolean)) \
    X(void, glCullFace, (GLenum)) \
    X(void, glBlendFunc, (GLenum, GLenum)) \
    X(GLenum, glGetError, (void)) \
    X(const GLubyte *, glGetString, (GLenum)) \
    X(void, glGetIntegerv, (GLenum, GLint *)) \
    X(void, glPixelStorei, (GLenum, GLint)) \
    X(void, glReadPixels, (GLint, GLint, GLsizei, GLsizei, GLenum, GLenum, void *)) \
    X(void, glGenTextures, (GLsizei, GLuint *)) \
    X(void, glDeleteTextures, (GLsizei, const GLuint *)) \
    X(void, glBindTexture, (GLenum, GLuint)) \
    X(void, glActiveTexture, (GLenum)) \
    X(void, glTexImage2D, (GLenum, GLint, GLint, GLsizei, GLsizei, GLint, GLenum, GLenum, const void *)) \
    X(void, glTexSubImage2D, (GLenum, GLint, GLint, GLint, GLsizei, GLsizei, GLenum, GLenum, const void *)) \
    X(void, glTexParameteri, (GLenum, GLenum, GLint)) \
    X(void, glDrawArrays, (GLenum, GLint, GLsizei)) \
    X(void, glDrawElements, (GLenum, GLsizei, GLenum, const void *)) \
    X(GLuint, glCreateShader, (GLenum)) \
    X(void, glShaderSource, (GLuint, GLsizei, const GLchar *const *, const GLint *)) \
    X(void, glCompileShader, (GLuint)) \
    X(void, glGetShaderiv, (GLuint, GLenum, GLint *)) \
    X(void, glGetShaderInfoLog, (GLuint, GLsizei, GLsizei *, GLchar *)) \
    X(void, glDeleteShader, (GLuint)) \
    X(GLuint, glCreateProgram, (void)) \
    X(void, glAttachShader, (GLuint, GLuint)) \
    X(void, glBindAttribLocation, (GLuint, GLuint, const GLchar *)) \
    X(void, glLinkProgram, (GLuint)) \
    X(void, glGetProgramiv, (GLuint, GLenum, GLint *)) \
    X(void, glGetProgramInfoLog, (GLuint, GLsizei, GLsizei *, GLchar *)) \
    X(void, glDeleteProgram, (GLuint)) \
    X(void, glUseProgram, (GLuint)) \
    X(GLint, glGetUniformLocation, (GLuint, const GLchar *)) \
    X(void, glUniform1i, (GLint, GLint)) \
    X(void, glUniform1f, (GLint, GLfloat)) \
    X(void, glUniform2f, (GLint, GLfloat, GLfloat)) \
    X(void, glUniform3f, (GLint, GLfloat, GLfloat, GLfloat)) \
    X(void, glUniform4f, (GLint, GLfloat, GLfloat, GLfloat, GLfloat)) \
    X(void, glUniform3fv, (GLint, GLsizei, const GLfloat *)) \
    X(void, glUniform1fv, (GLint, GLsizei, const GLfloat *)) \
    X(void, glUniformMatrix4fv, (GLint, GLsizei, GLboolean, const GLfloat *)) \
    X(void, glGenBuffers, (GLsizei, GLuint *)) \
    X(void, glDeleteBuffers, (GLsizei, const GLuint *)) \
    X(void, glBindBuffer, (GLenum, GLuint)) \
    X(void, glBufferData, (GLenum, GLsizeiptr, const void *, GLenum)) \
    X(void, glBufferSubData, (GLenum, GLintptr, GLsizeiptr, const void *)) \
    X(void, glGenVertexArrays, (GLsizei, GLuint *)) \
    X(void, glDeleteVertexArrays, (GLsizei, const GLuint *)) \
    X(void, glBindVertexArray, (GLuint)) \
    X(void, glEnableVertexAttribArray, (GLuint)) \
    X(void, glVertexAttribPointer, (GLuint, GLint, GLenum, GLboolean, GLsizei, const void *)) \
    X(void, glVertexAttribDivisor, (GLuint, GLuint)) \
    X(void, glDrawElementsInstanced, (GLenum, GLsizei, GLenum, const void *, GLsizei)) \
    X(void, glDrawArraysInstanced, (GLenum, GLint, GLsizei, GLsizei)) \
    X(void, glGenFramebuffers, (GLsizei, GLuint *)) \
    X(void, glDeleteFramebuffers, (GLsizei, const GLuint *)) \
    X(void, glBindFramebuffer, (GLenum, GLuint)) \
    X(void, glFramebufferTexture2D, (GLenum, GLenum, GLenum, GLuint, GLint)) \
    X(GLenum, glCheckFramebufferStatus, (GLenum)) \
    X(void, glDrawBuffers, (GLsizei, const GLenum *)) \
    X(void, glReadBuffer, (GLenum)) \
    X(void, glColorMask, (GLboolean, GLboolean, GLboolean, GLboolean)) \
    X(void, glPolygonOffset, (GLfloat, GLfloat)) \
    X(void, glGenRenderbuffers, (GLsizei, GLuint *)) \
    X(void, glDeleteRenderbuffers, (GLsizei, const GLuint *)) \
    X(void, glBindRenderbuffer, (GLenum, GLuint)) \
    X(void, glRenderbufferStorage, (GLenum, GLenum, GLsizei, GLsizei)) \
    X(void, glFramebufferRenderbuffer, (GLenum, GLenum, GLenum, GLuint)) \
    X(void, glBlitFramebuffer, (GLint, GLint, GLint, GLint, GLint, GLint, GLint, GLint, GLbitfield, GLenum))

#define BS_GL_DECL(ret, name, args) typedef ret (APIENTRY *bs_pfn_##name) args; extern bs_pfn_##name bs_##name;
BS_GL_FUNCS(BS_GL_DECL)
#undef BS_GL_DECL

#define glClear bs_glClear
#define glClearColor bs_glClearColor
#define glViewport bs_glViewport
#define glScissor bs_glScissor
#define glEnable bs_glEnable
#define glDisable bs_glDisable
#define glDepthFunc bs_glDepthFunc
#define glDepthMask bs_glDepthMask
#define glCullFace bs_glCullFace
#define glBlendFunc bs_glBlendFunc
#define glGetError bs_glGetError
#define glGetString bs_glGetString
#define glGetIntegerv bs_glGetIntegerv
#define glPixelStorei bs_glPixelStorei
#define glReadPixels bs_glReadPixels
#define glGenTextures bs_glGenTextures
#define glDeleteTextures bs_glDeleteTextures
#define glBindTexture bs_glBindTexture
#define glActiveTexture bs_glActiveTexture
#define glTexImage2D bs_glTexImage2D
#define glTexSubImage2D bs_glTexSubImage2D
#define glTexParameteri bs_glTexParameteri
#define glDrawArrays bs_glDrawArrays
#define glDrawElements bs_glDrawElements
#define glCreateShader bs_glCreateShader
#define glShaderSource bs_glShaderSource
#define glCompileShader bs_glCompileShader
#define glGetShaderiv bs_glGetShaderiv
#define glGetShaderInfoLog bs_glGetShaderInfoLog
#define glDeleteShader bs_glDeleteShader
#define glCreateProgram bs_glCreateProgram
#define glAttachShader bs_glAttachShader
#define glBindAttribLocation bs_glBindAttribLocation
#define glLinkProgram bs_glLinkProgram
#define glGetProgramiv bs_glGetProgramiv
#define glGetProgramInfoLog bs_glGetProgramInfoLog
#define glDeleteProgram bs_glDeleteProgram
#define glUseProgram bs_glUseProgram
#define glGetUniformLocation bs_glGetUniformLocation
#define glUniform1i bs_glUniform1i
#define glUniform1f bs_glUniform1f
#define glUniform2f bs_glUniform2f
#define glUniform3f bs_glUniform3f
#define glUniform4f bs_glUniform4f
#define glUniform3fv bs_glUniform3fv
#define glUniform1fv bs_glUniform1fv
#define glUniformMatrix4fv bs_glUniformMatrix4fv
#define glGenBuffers bs_glGenBuffers
#define glDeleteBuffers bs_glDeleteBuffers
#define glBindBuffer bs_glBindBuffer
#define glBufferData bs_glBufferData
#define glBufferSubData bs_glBufferSubData
#define glGenVertexArrays bs_glGenVertexArrays
#define glDeleteVertexArrays bs_glDeleteVertexArrays
#define glBindVertexArray bs_glBindVertexArray
#define glEnableVertexAttribArray bs_glEnableVertexAttribArray
#define glVertexAttribPointer bs_glVertexAttribPointer
#define glVertexAttribDivisor bs_glVertexAttribDivisor
#define glDrawElementsInstanced bs_glDrawElementsInstanced
#define glDrawArraysInstanced bs_glDrawArraysInstanced
#define glGenFramebuffers bs_glGenFramebuffers
#define glDeleteFramebuffers bs_glDeleteFramebuffers
#define glBindFramebuffer bs_glBindFramebuffer
#define glFramebufferTexture2D bs_glFramebufferTexture2D
#define glCheckFramebufferStatus bs_glCheckFramebufferStatus
#define glDrawBuffers bs_glDrawBuffers
#define glReadBuffer bs_glReadBuffer
#define glColorMask bs_glColorMask
#define glPolygonOffset bs_glPolygonOffset
#define glGenRenderbuffers bs_glGenRenderbuffers
#define glDeleteRenderbuffers bs_glDeleteRenderbuffers
#define glBindRenderbuffer bs_glBindRenderbuffer
#define glRenderbufferStorage bs_glRenderbufferStorage
#define glFramebufferRenderbuffer bs_glFramebufferRenderbuffer
#define glBlitFramebuffer bs_glBlitFramebuffer

/* Resolve all functions from the current context; returns 1 when all were found. */
int bs_gl_load(void);
#endif
#endif
