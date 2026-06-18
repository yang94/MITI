#pragma once

#include <QColor>
#include <QFont>
#include <QString>

/// Design tokens matching the macOS MiaoTie design system
namespace DesignTokens
{

// ---- Dark Theme (default) ----
namespace Dark {
    inline constexpr const char* Background = "#1C1C1E";
    inline constexpr const char* Surface = "#2C2C2E";
    inline constexpr const char* SurfaceSecondary = "#3A3A3C";
    inline constexpr const char* Separator = "#38383A";
    inline constexpr const char* TextPrimary = "#FFFFFF";
    inline constexpr const char* TextSecondary = "#98989E";
    inline constexpr const char* TextTertiary = "#636366";
    inline constexpr const char* Accent = "#0A84FF";
    inline constexpr const char* AccentHover = "#409CFF";
    inline constexpr const char* Danger = "#FF453A";
    inline constexpr const char* Success = "#30D158";
    inline constexpr const char* Warning = "#FFD60A";

    inline QColor bg() { return QColor(Background); }
    inline QColor surface() { return QColor(Surface); }
    inline QColor surface2() { return QColor(SurfaceSecondary); }
    inline QColor separator() { return QColor(Separator); }
    inline QColor text1() { return QColor(TextPrimary); }
    inline QColor text2() { return QColor(TextSecondary); }
    inline QColor text3() { return QColor(TextTertiary); }
    inline QColor accent() { return QColor(Accent); }
}

// ---- Panel Dimensions ----
inline constexpr int PanelCompactWidth = 420;
inline constexpr int PanelFullWidth = 680;
inline constexpr int PanelMaxHeight = 600;
inline constexpr int CardHeight = 52;

// ---- Fonts ----
inline constexpr const char* FontFamily = "Segoe UI";
inline constexpr const char* FontFamilyMono = "Cascadia Code, Consolas, monospace";

// ---- Radii ----
inline constexpr int RadiusSmall = 6;
inline constexpr int RadiusMedium = 10;
inline constexpr int RadiusLarge = 16;

// ---- Spacing ----
inline constexpr int SpacingXS = 4;
inline constexpr int SpacingSM = 8;
inline constexpr int SpacingMD = 12;
inline constexpr int SpacingLG = 16;
inline constexpr int SpacingXL = 24;

// ---- Animation ----
inline constexpr int AnimDurationFast = 150;
inline constexpr int AnimDurationNormal = 250;
inline constexpr int AnimDurationSlow = 400;

// ---- Glass Effect ----
inline constexpr int GlassBlurRadius = 30;
inline constexpr double GlassOpacity = 0.75;

} // namespace DesignTokens

/// Generate global stylesheet
QString appStyleSheet();
