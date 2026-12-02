// gl_core.h —— 只声明我们真正用到的 GL 入口
//
// 策略：
//   GL 1.1 直接用 <GL/gl.h> 里的声明，链接 opengl32
//   GL 2.0+ 只有 Windows 的 opengl32 里没有，靠 SDL_GL_GetProcAddress 运行期加载
//
// 这样不引入 glad / glew / 任何生成器，代价是每加一个函数要手写一行。
#pragma once

#include <GL/gl.h>
#include <cstddef>

// ---------------- 缺失的类型 ----------------
using GLchar      = char;
using GLsizeiptr  = std::ptrdiff_t;
using GLintptr    = std::ptrdiff_t;

// ---------------- 缺失的常量 ----------------
#ifndef GL_ARRAY_BUFFER
#define GL_ARRAY_BUFFER 0x8892
#endif
#ifndef GL_STATIC_DRAW
#define GL_STATIC_DRAW 0x88E4
#endif
#ifndef GL_FRAGMENT_SHADER
#define GL_FRAGMENT_SHADER 0x8B30
#endif
#ifndef GL_VERTEX_SHADER
#define GL_VERTEX_SHADER 0x8B31
#endif
#ifndef GL_COMPILE_STATUS
#define GL_COMPILE_STATUS 0x8B81
#endif
#ifndef GL_LINK_STATUS
#define GL_LINK_STATUS 0x8B82
#endif
#ifndef GL_INFO_LOG_LENGTH
#define GL_INFO_LOG_LENGTH 0x8B84
#endif

// ---------------- 2.0+ 入口：函数指针 ----------------
extern "C" {

typedef void (APIENTRY* PFN_glGenBuffers)(GLsizei, GLuint*);
typedef void (APIENTRY* PFN_glBindBuffer)(GLenum, GLuint);
typedef void (APIENTRY* PFN_glBufferData)(GLenum, GLsizeiptr, const void*, GLenum);
typedef void (APIENTRY* PFN_glGenVertexArrays)(GLsizei, GLuint*);
typedef void (APIENTRY* PFN_glBindVertexArray)(GLuint);
typedef void (APIENTRY* PFN_glEnableVertexAttribArray)(GLuint);
typedef void (APIENTRY* PFN_glVertexAttribPointer)(GLuint, GLint, GLenum, GLboolean, GLsizei, const void*);

typedef GLuint (APIENTRY* PFN_glCreateShader)(GLenum);
typedef void   (APIENTRY* PFN_glShaderSource)(GLuint, GLsizei, const GLchar* const*, const GLint*);
typedef void   (APIENTRY* PFN_glCompileShader)(GLuint);
typedef void   (APIENTRY* PFN_glGetShaderiv)(GLuint, GLenum, GLint*);
typedef void   (APIENTRY* PFN_glGetShaderInfoLog)(GLuint, GLsizei, GLsizei*, GLchar*);

typedef GLuint (APIENTRY* PFN_glCreateProgram)(void);
typedef void   (APIENTRY* PFN_glAttachShader)(GLuint, GLuint);
typedef void   (APIENTRY* PFN_glLinkProgram)(GLuint);
typedef void   (APIENTRY* PFN_glGetProgramiv)(GLuint, GLenum, GLint*);
typedef void   (APIENTRY* PFN_glGetProgramInfoLog)(GLuint, GLsizei, GLsizei*, GLchar*);
typedef void   (APIENTRY* PFN_glUseProgram)(GLuint);

typedef GLint (APIENTRY* PFN_glGetUniformLocation)(GLuint, const GLchar*);
typedef void  (APIENTRY* PFN_glUniform1f)(GLint, GLfloat);
typedef void  (APIENTRY* PFN_glUniform3f)(GLint, GLfloat, GLfloat, GLfloat);

extern PFN_glGenBuffers             glGenBuffers;
extern PFN_glBindBuffer             glBindBuffer;
extern PFN_glBufferData             glBufferData;
extern PFN_glGenVertexArrays        glGenVertexArrays;
extern PFN_glBindVertexArray        glBindVertexArray;
extern PFN_glEnableVertexAttribArray glEnableVertexAttribArray;
extern PFN_glVertexAttribPointer    glVertexAttribPointer;

extern PFN_glCreateShader       glCreateShader;
extern PFN_glShaderSource       glShaderSource;
extern PFN_glCompileShader      glCompileShader;
extern PFN_glGetShaderiv        glGetShaderiv;
extern PFN_glGetShaderInfoLog   glGetShaderInfoLog;

extern PFN_glCreateProgram      glCreateProgram;
extern PFN_glAttachShader       glAttachShader;
extern PFN_glLinkProgram        glLinkProgram;
extern PFN_glGetProgramiv       glGetProgramiv;
extern PFN_glGetProgramInfoLog  glGetProgramInfoLog;
extern PFN_glUseProgram         glUseProgram;

extern PFN_glGetUniformLocation glGetUniformLocation;
extern PFN_glUniform1f          glUniform1f;
extern PFN_glUniform3f          glUniform3f;

} // extern "C"

// 加载全部入口；返回 false 表示缺函数
bool gl_load() noexcept;
