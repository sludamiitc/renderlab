# renderlab

C++26 + 模块 + SDL3 + OpenGL 3.3 + Dear ImGui 的渲染器实验台。

## 快速开始

```powershell
.\build.ps1              # 构建 + 运行
.\build.ps1 -NoRun       # 只构建
.\build.ps1 -Release     # 优化构建
.\build.ps1 -Clean       # 全清（含 gcm.cache 和 libimgui.a）
```

产物：`out/renderlab.exe`（SDL3.dll 会自动拷到旁边）。

自动化验证（跑固定帧数后自己退出）：

```powershell
.\out\renderlab.exe 120
```

实测输出：

```
[rlab] GL  3.3.0 NVIDIA 617.42
[rlab] GPU NVIDIA GeForce RTX 5070 Laptop GPU/PCIe/SSE2
rendered 120 frames in 0.43 s (avg 3.58 ms)
```

---

## 目录结构

```
renderlab/
├── build.ps1                  构建脚本（无 CMake，无隐藏步骤）
├── compile_commands.json      clangd 用（tools/gen_compile_db.ps1 生成）
├── .clangd                    clangd 兜底配置
├── src/
│   ├── rlab.cppm              模块接口单元：export module rlab; + 内部段
│   ├── gl.cpp                 实现：GL 2.0+ 函数指针加载（普通 TU，不在模块里）
│   ├── frame.cpp              实现：着色器 / VAO / 三角形
│   ├── window.cpp             实现：SDL3 窗口、GL 上下文、公开 API 本体
│   ├── ui.cpp                 实现：ImGui 初始化与帧
│   ├── main.cpp               导入方：import rlab;
│   └── gl_core.h              GL 2.0+ 入口的手写声明（只用到的那些）
├── tools/
│   ├── gen_compile_db.ps1     重新生成 compile_commands.json
│   └── fetch_vendor.ps1       把 vendor/imgui 换成 GitHub 上游 git 仓库
├── vendor/
│   ├── sdl3/include/SDL3/     SDL3 C 头文件
│   ├── imgui/                 imgui 1.92.9b 源码 + backends
│   └── lib/SDL3.lib, SDL3.dll, libimgui.a
└── out/                       构建产物（含 gcm.cache 的兄弟目录在根上）
```

---

## 依赖来源

| 库 | 来源 | 状态 |
| --- | --- | --- |
| **SDL3 3.4.2** | `~/Dev/odin/vendor/sdl3` 复制（`include/*.h` + `SDL3.lib` + `SDL3.dll`） | ✅ 实测可链接可运行 |
| **Dear ImGui 1.92.9b** | 当前：`202hw/reference/odin-imgui/build/deps/imgui` 的拷贝；用 g++ 编成 `vendor/lib/libimgui.a` | ⚠️ 待换成上游 git clone，见下 |
| **OpenGL** | MSYS2 的 `opengl32`（GL 1.1 直接链接）+ `src/gl_core.h` 手写声明（2.0+ 靠 `SDL_GL_GetProcAddress` 加载） | ✅ 无 glad/glew 依赖 |

### 为什么 imgui 不用 Odin vendor 里那个 `.lib`

`~/Dev/odin/vendor/imgui/imgui_windows_x86_64.lib` 是 **MSVC 编译**的 C++ 静态库（6.1 MB），
符号是 MSVC 名字修饰。MinGW 链接会直接失败：

```
undefined reference to `ImGui::CreateContext()'
```

所以要用源码重编。当前用的是磁盘上现成的 1.92.9b 源码拷贝（功能等价，但没有 git 历史）。

**换成上游 git 仓库**（需要能连 GitHub，先把你 `.gitconfig` 里配的
`http://127.0.0.1:7993` 代理开起来）：

```powershell
.\tools\fetch_vendor.ps1                      # 用 gitconfig 里的代理
.\tools\fetch_vendor.ps1 -Proxy http://127.0.0.1:7890
.\tools\fetch_vendor.ps1 -Tag v1.92.9 -NoProxy
```

它会 clone `ocornut/imgui` 到 `vendor/imgui`、删掉旧的 `libimgui.a`，然后 `.\build.ps1` 重建。
之后升级就是 `git -C vendor/imgui pull`。

---

## 模块布局（对应 `cpp4renderer/13-模块的文件布局与导出关系.md`）

一个 `.cppm` + 四个 `.cpp`，全部同一个 `export module rlab;`：

| 文件 | 角色 | 看得见什么 |
| --- | --- | --- |
| `rlab.cppm` | 接口单元 | 内部分为 `export namespace rlab`（公开）和 `namespace rlab::detail`（内部） |
| `window.cpp` / `frame.cpp` / `ui.cpp` | 实现单元 `module rlab;` | 两段都看得见（接口单元隐式导入） |
| `gl.cpp` | **普通 TU**（不写 `module rlab;`） | GL 指针变量的*定义*必须留在 global module |
| `main.cpp` | 导入方 `import rlab;` | **只有** `export namespace rlab` 里的名字 |

### 踩过的两个坑

**1. `gl.cpp` 不能写成实现单元。**

```cpp
module rlab;                                   // ← 有这行就炸
extern "C" { PFN_glCreateShader glCreateShader = nullptr; }
```

```
error: conflicting declaration of 'glCreateShader' in module 'rlab'
```

因为 `gl_core.h`（在 GMF 里 include）声明的是 **global module** 实体，而在模块 purview 里定义它
就是"同名但不同模块"。所以 GL 的定义留在普通 TU，模块里的 `window.cpp` 通过 GMF 里的声明调用它。

**2. 实现单元之间互相看不见。**

`window.cpp` 里的 `detail::g_window` 如果不在 `rlab.cppm` 的内部段声明，`ui.cpp` 就找不到。
所以**跨 `.cpp` 的内部状态一律写在 `.cppm` 的内部段**。

---

## 边界规则（`cpp4renderer/07-隐式调用边界.md`）

当前代码遵守的部分：

- 无析构驱动的资源管理：`init()` / `shutdown()` 显式配对，没有 RAII 包装
- 公开接口只暴露 `Plain` 值类型（`Config`），SDL 与 GL 类型全部藏在 `void*` 后面
- 无 `export using namespace`
- `noexcept` 覆盖所有公开函数
- 无异常、无 RTTI（imgui 编译时加了 `-fno-rtti`）
- GL 入口是显式函数指针，缺函数会打印 `[gl] missing: xxx`

---

## IDE 支持

```powershell
.\tools\gen_compile_db.ps1      # 改了编译选项后重新生成
```

clangd 在 `src/rlab.cppm` 上是 **0 error**。但 `src/window.cpp` 这类导入方会出现：

```
[module_not_found] Line 6: module 'rlab' not found
```

原因是构建用的是 **GCC 的 `gcm.cache`**，clangd（clang）读不了这个二进制格式。
这是编译器之间的格式壁垒，不是配置问题。文件自身的语法/补全正常，只是跨模块的符号解析退化。

---

## 下一步可以做的

- [ ] `tools/fetch_vendor.ps1` 撤掉临时 imgui 源码
- [ ] 三角形换成 index buffer + 深度
- [ ] `src/arena.cpp` 接上 arena 分配器
- [ ] 热重载：把 GL 管线放进 DLL，数组归宿主（见 `mini_rhi/hot_reload`）
