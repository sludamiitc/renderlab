#include "gl_core.h"
#include <SDL3/SDL.h>
#include <cstdio>

// ============================================================
// 函数指针的定义（声明在 gl_core.h）
// ============================================================
extern "C" {
PFN_glGenBuffers             glGenBuffers             = nullptr;
PFN_glBindBuffer             glBindBuffer             = nullptr;
PFN_glBufferData             glBufferData             = nullptr;
PFN_glGenVertexArrays        glGenVertexArrays        = nullptr;
PFN_glBindVertexArray        glBindVertexArray        = nullptr;
PFN_glEnableVertexAttribArray glEnableVertexAttribArray = nullptr;
PFN_glVertexAttribPointer    glVertexAttribPointer    = nullptr;

PFN_glCreateShader     glCreateShader     = nullptr;
PFN_glShaderSource     glShaderSource     = nullptr;
PFN_glCompileShader    glCompileShader    = nullptr;
PFN_glGetShaderiv      glGetShaderiv      = nullptr;
PFN_glGetShaderInfoLog glGetShaderInfoLog = nullptr;

PFN_glCreateProgram     glCreateProgram     = nullptr;
PFN_glAttachShader      glAttachShader      = nullptr;
PFN_glLinkProgram       glLinkProgram       = nullptr;
PFN_glGetProgramiv      glGetProgramiv      = nullptr;
PFN_glGetProgramInfoLog glGetProgramInfoLog = nullptr;
PFN_glUseProgram        glUseProgram        = nullptr;

PFN_glGetUniformLocation glGetUniformLocation = nullptr;
PFN_glUniform1f          glUniform1f          = nullptr;
PFN_glUniform3f          glUniform3f          = nullptr;
}

namespace {

template <class Fn>
bool slot(Fn& out, const char* name) noexcept {
  auto p = SDL_GL_GetProcAddress(name);
  out = reinterpret_cast<Fn>(p);
  if (!p) std::printf("[gl] missing: %s\n", name);
  return p != nullptr;
}

} // namespace

bool gl_load() noexcept {
  bool ok = true;
  ok &= slot(glGenBuffers,              "glGenBuffers");
  ok &= slot(glBindBuffer,              "glBindBuffer");
  ok &= slot(glBufferData,              "glBufferData");
  ok &= slot(glGenVertexArrays,         "glGenVertexArrays");
  ok &= slot(glBindVertexArray,         "glBindVertexArray");
  ok &= slot(glEnableVertexAttribArray, "glEnableVertexAttribArray");
  ok &= slot(glVertexAttribPointer,     "glVertexAttribPointer");

  ok &= slot(glCreateShader,     "glCreateShader");
  ok &= slot(glShaderSource,     "glShaderSource");
  ok &= slot(glCompileShader,    "glCompileShader");
  ok &= slot(glGetShaderiv,      "glGetShaderiv");
  ok &= slot(glGetShaderInfoLog, "glGetShaderInfoLog");

  ok &= slot(glCreateProgram,     "glCreateProgram");
  ok &= slot(glAttachShader,      "glAttachShader");
  ok &= slot(glLinkProgram,       "glLinkProgram");
  ok &= slot(glGetProgramiv,      "glGetProgramiv");
  ok &= slot(glGetProgramInfoLog, "glGetProgramInfoLog");
  ok &= slot(glUseProgram,        "glUseProgram");

  ok &= slot(glGetUniformLocation, "glGetUniformLocation");
  ok &= slot(glUniform1f,          "glUniform1f");
  ok &= slot(glUniform3f,          "glUniform3f");
  return ok;
}
