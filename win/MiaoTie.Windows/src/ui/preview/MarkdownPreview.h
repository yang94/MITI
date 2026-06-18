#pragma once

#include <QWidget>
#include <QTextEdit>

/// Simple Markdown-to-RichText preview
class MarkdownPreview : public QWidget
{
    Q_OBJECT

public:
    explicit MarkdownPreview(QWidget *parent = nullptr);

    void setMarkdown(const QString &markdown);
    void clear();

private:
    void setupUi();
    QString markdownToHtml(const QString &md) const;

    QTextEdit *m_viewer = nullptr;
};
