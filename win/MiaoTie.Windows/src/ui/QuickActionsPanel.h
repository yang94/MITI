#pragma once

#include <QWidget>
#include <QVBoxLayout>
#include <QPushButton>

/// Panel hosting all quick action tools
class QuickActionsPanel : public QWidget
{
    Q_OBJECT

public:
    explicit QuickActionsPanel(QWidget *parent = nullptr);

    void showPanel();

protected:
    void paintEvent(QPaintEvent *event) override;
    bool event(QEvent *event) override;

private:
    void setupUi();
    void openTool(const QString &toolName);

    QWidget *m_container = nullptr;
};
