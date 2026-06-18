#include "DesignTokens.h"

QString appStyleSheet()
{
    return QStringLiteral(R"(
        /* ---- Base ---- */
        * {
            font-family: "%1";
        }

        /* ---- Scrollbar ---- */
        QScrollBar:vertical {
            background: %2;
            width: 6px;
            margin: 0;
            border-radius: 3px;
        }
        QScrollBar::handle:vertical {
            background: %3;
            min-height: 30px;
            border-radius: 3px;
        }
        QScrollBar::handle:vertical:hover {
            background: %4;
        }
        QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical {
            height: 0;
        }
        QScrollBar::add-page:vertical, QScrollBar::sub-page:vertical {
            background: none;
        }

        /* ---- Tooltip ---- */
        QToolTip {
            background: %2;
            color: %5;
            border: 1px solid %6;
            border-radius: 6px;
            padding: 4px 8px;
            font-size: 12px;
        }
    )")
    .arg(DesignTokens::FontFamily)
    .arg(DesignTokens::Dark::Background)
    .arg(DesignTokens::Dark::TextTertiary)
    .arg(DesignTokens::Dark::TextSecondary)
    .arg(DesignTokens::Dark::TextPrimary)
    .arg(DesignTokens::Dark::Separator);
}
