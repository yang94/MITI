#pragma once

#include <QWidget>
#include <QTextEdit>
#include <QLabel>

/// Syntax-highlighted code preview (using rich text colored by keyword matching)
class CodePreview : public QWidget
{
    Q_OBJECT

public:
    explicit CodePreview(QWidget *parent = nullptr);

    void setCode(const QString &code, const QString &language = QString());
    void clear();

private:
    void setupUi();
    QString detectLanguage(const QString &code) const;
    void applyHighlighting(const QString &code, const QString &language);

    QTextEdit *m_editor = nullptr;
    QLabel *m_langLabel = nullptr;
    QWidget *m_header = nullptr;
};
