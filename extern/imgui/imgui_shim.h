#ifndef BOX2D_LITE_IMGUI_SHIM_H
#define BOX2D_LITE_IMGUI_SHIM_H

#ifdef __cplusplus
extern "C" {
#endif

int  uiInit(void* window, float font_scale);
void uiShutdown(void);

void uiNewFrame(void);
void uiRender(void);

void uiText(float x, float y, const char* text);

#ifdef __cplusplus
}
#endif

#endif
