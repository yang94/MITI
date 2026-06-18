#pragma once

#include <QDialog>
#include <QLineEdit>
#include <QLabel>

class CalculatorTool : public QDialog
{
    Q_OBJECT

public:
    explicit CalculatorTool(QWidget *parent = nullptr);

private:
    void evaluate();

    QLineEdit *m_input = nullptr;
    QLabel *m_result = nullptr;
    QLabel *m_history = nullptr;
    QStringList m_historyItems;
};
