#include <QApplication>
#include <QSharedMemory>
#include <QMessageBox>
#include "app/Application.h"

int main(int argc, char *argv[])
{
    // Single instance check
    QSharedMemory sharedMemory("MiaoTie_SingleInstance");
    if (!sharedMemory.create(1)) {
        QApplication tempApp(argc, argv);
        QMessageBox::information(nullptr, QStringLiteral("妙贴"),
                                 QStringLiteral("妙贴 已经在运行中。"));
        return 0;
    }

    // High-DPI support
#if QT_VERSION < QT_VERSION_CHECK(6, 0, 0)
    QApplication::setAttribute(Qt::AA_EnableHighDpiScaling);
    QApplication::setAttribute(Qt::AA_UseHighDpiPixmaps);
#endif

    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("妙贴"));
    app.setApplicationDisplayName(QStringLiteral("妙贴"));
    app.setOrganizationName(QStringLiteral("MiaoTie"));
    app.setQuitOnLastWindowClosed(false); // Tray app

    Application miaoTie;
    miaoTie.initialize();

    return app.exec();
}
