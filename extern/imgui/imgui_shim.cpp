#include "imgui/imgui.h"
#include "imgui/imgui_impl_glfw.h"
#include "imgui/imgui_impl_opengl2.h"

#define GLFW_INCLUDE_NONE
#include "GLFW/glfw3.h"
#include "imgui_shim.h"

extern "C" int uiInit(void* window, float font_scale)
{
    IMGUI_CHECKVERSION();
    ImGui::CreateContext();
    ImGui::StyleColorsClassic();

    if (!ImGui_ImplGlfw_InitForOpenGL(static_cast<GLFWwindow*>(window), true))
    {
        ImGui::DestroyContext();
        return 0;
    }

    if (!ImGui_ImplOpenGL2_Init())
    {
        ImGui_ImplGlfw_Shutdown();
        ImGui::DestroyContext();
        return 0;
    }

    ImGuiIO& io = ImGui::GetIO();
    io.FontGlobalScale = font_scale;
    return 1;
}

extern "C" void uiShutdown(void)
{
    ImGui_ImplOpenGL2_Shutdown();
    ImGui_ImplGlfw_Shutdown();
    ImGui::DestroyContext();
}

extern "C" void uiNewFrame(void)
{
    ImGui_ImplOpenGL2_NewFrame();
    ImGui_ImplGlfw_NewFrame();
    ImGui::NewFrame();
    ImGui::SetNextWindowPos(ImVec2(10.0f, 10.0f));
}

extern "C" void uiRender(void)
{
    ImGui::Render();
    ImGui_ImplOpenGL2_RenderDrawData(ImGui::GetDrawData());
}

extern "C" void uiText(float x, float y, const char* text)
{
    ImGui::Begin("Overlay", NULL, ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoInputs | ImGuiWindowFlags_AlwaysAutoResize | ImGuiWindowFlags_NoScrollbar);
    ImGui::SetCursorPos(ImVec2(x, y));
    ImGui::TextColored(ImColor(230, 153, 153, 255), "%s", text);
    ImGui::End();
}
