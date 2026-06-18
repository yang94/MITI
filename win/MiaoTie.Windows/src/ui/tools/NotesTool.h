#pragma once

#include <QDialog>
#include <QTextEdit>
#include <QLabel>

class NotesTool : public QDialog
{
    Q_OBJECT

public:
    explicit NotesTool(QWidget *parent = nullptr);

private:
    void saveNote();
    void loadNote();

    QTextEdit *m_editor = nullptr;
    QLabel *m_status = nullptr;
};
