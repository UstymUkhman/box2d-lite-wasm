#ifndef BOX2D_LITE_IMGUI_SHIM_H
#define BOX2D_LITE_IMGUI_SHIM_H

#ifdef __cplusplus
extern "C" {
#endif

// The native viewer talks to Dear ImGui through this small C ABI so that the
// Zig side never has to deal with translated C++ classes or namespaces.

int  ui_init(void* window, float font_scale);
void ui_shutdown(void);

void ui_new_frame(void);
void ui_render(void);

void ui_text(float x, float y, const char* text);

#ifdef __cplusplus
}
#endif

#endif
