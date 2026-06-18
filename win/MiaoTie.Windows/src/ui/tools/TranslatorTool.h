#pragma once

#include <QDialog>
#include <QTextEdit>
#include <QLabel>

class TranslatorTool : public QDialog
{
    Q_OBJECT

public:
    explicit TranslatorTool(QWidget *parent = nullptr);

private:
    void translate();

    QTextEdit *m_input = nullptr;
    QTextEdit *m_output = nullptr;
    QLabel *m_status = nullptr;
};
