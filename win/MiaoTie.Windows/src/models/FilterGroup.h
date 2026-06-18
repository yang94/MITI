#pragma once

#include "ClipboardContentType.h"
#include <QString>
#include <QStringList>
#include <QList>

/// Represents a single filter group for the sidebar
struct FilterGroup
{
    QString name;
    QString icon;
    ContentCategory filterType;
    bool showCount = true;

    static QList<FilterGroup> allFilters()
    {
        return {
            {QStringLiteral("全部"), QStringLiteral("📋"), ContentCategory::Unknown},
            {QStringLiteral("文本"), QStringLiteral("Aa"), ContentCategory::Text},
            {QStringLiteral("图片"), QStringLiteral("🖼"), ContentCategory::Image},
            {QStringLiteral("文件"), QStringLiteral("📄"), ContentCategory::File},
            {QStringLiteral("链接"), QStringLiteral("🔗"), ContentCategory::URL},
            {QStringLiteral("彩色"), QStringLiteral("🎨"), ContentCategory::Color},
            {QStringLiteral("联系人"), QStringLiteral("👤"), ContentCategory::Contact},
        };
    }
};

/// Current search/filter state
struct SearchFilter
{
    QString searchText;
    ContentCategory categoryFilter = ContentCategory::Unknown; // Unknown = All

    bool isEmpty() const {
        return searchText.isEmpty() && categoryFilter == ContentCategory::Unknown;
    }
};
