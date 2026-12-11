
#include <QApplication>
#include <QDialog>
#include <QLabel>
#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QPushButton>
#include <QListWidget>
#include <QPlainTextEdit>
#include <QMessageBox>
#include <QPixmap>
#include <QIcon>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGroupBox>

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);

    // Project folders
    QString sharedDir =
            QDir::homePath() + "/CyberGuardShared";

    QString imagesDir =
            sharedDir + "/captured_images";

    QString logFile =
            sharedDir + "/events.log";

    // Main window
    QDialog window;

    window.setWindowTitle("Cyber Guard Security Dashboard");
    window.resize(1000, 750);
//Maximize Minimize
    window.setWindowFlags(
    Qt::Window |
    Qt::WindowMinimizeButtonHint |
    Qt::WindowMaximizeButtonHint |
    Qt::WindowCloseButtonHint
);

window.setMinimumSize(800, 600);

    window.setStyleSheet(
        "QDialog { background-color: #101827; color: white; }"
        "QLabel { color: white; }"
        "QGroupBox {"
        " color: #55b9ff;"
        " font-size: 16px;"
        " font-weight: bold;"
        " border: 1px solid #34445c;"
        " border-radius: 8px;"
        " margin-top: 12px;"
        " padding: 10px;"
        "}"
        "QGroupBox::title {"
        " subcontrol-origin: margin;"
        " left: 12px;"
        " padding: 0 5px;"
        "}"
        "QListWidget, QPlainTextEdit {"
        " background-color: #192638;"
        " color: white;"
        " border: 1px solid #34445c;"
        " border-radius: 6px;"
        " padding: 8px;"
        "}"
        "QPushButton {"
        " background-color: #2878d0;"
        " color: white;"
        " padding: 10px;"
        " border-radius: 5px;"
        " font-size: 13px;"
        "}"
        "QPushButton:hover { background-color: #4095ee; }"
    );

    QVBoxLayout *mainLayout =
            new QVBoxLayout(&window);

    // Heading
    QLabel *title =
            new QLabel("CYBER GUARD");

    title->setAlignment(Qt::AlignCenter);

    title->setStyleSheet(
        "font-size: 28px;"
        "font-weight: bold;"
        "color: #55b9ff;"
        "padding: 10px;"
    );

    QLabel *subtitle =
            new QLabel("Security Monitoring Dashboard");

    subtitle->setAlignment(Qt::AlignCenter);

    // Image count
    QLabel *photoCount =
            new QLabel("Captured Photos: 0");

    // Photo gallery
    QGroupBox *photoBox =
            new QGroupBox("Captured Images");

    QVBoxLayout *photoLayout =
            new QVBoxLayout(photoBox);

    QListWidget *photoList =
            new QListWidget;

    photoList->setViewMode(QListWidget::IconMode);
    photoList->setIconSize(QSize(260, 190));
    photoList->setGridSize(QSize(290, 240));
    photoList->setResizeMode(QListWidget::Adjust);
    photoList->setMovement(QListWidget::Static);
    photoList->setSelectionMode(
                QAbstractItemView::ExtendedSelection);

    photoList->setSpacing(12);
    photoList->setMinimumHeight(250);

    photoLayout->addWidget(photoCount);
    photoLayout->addWidget(photoList);

    // Event log section
    QGroupBox *logBox =
            new QGroupBox("Security Event Logs");

    QVBoxLayout *logLayout =
            new QVBoxLayout(logBox);

    QLabel *logCount =
            new QLabel("Total Events: 0");

    QPlainTextEdit *eventLogs =
            new QPlainTextEdit;

    eventLogs->setReadOnly(true);
    eventLogs->setPlaceholderText(
                "Security events will appear here.");

    eventLogs->setMinimumHeight(180);

    logLayout->addWidget(logCount);
    logLayout->addWidget(eventLogs);

    // Buttons
    QPushButton *deleteButton =
            new QPushButton("Delete Selected Photos");

    QPushButton *refreshButton =
            new QPushButton("Refresh");

    QPushButton *clearButton =
            new QPushButton("Clear Event Logs");

    QPushButton *closeButton =
            new QPushButton("Close");

    deleteButton->setStyleSheet(
        "background-color: #c0392b;"
    );

    clearButton->setStyleSheet(
        "background-color: #b9770e;"
    );

    QHBoxLayout *buttonLayout =
            new QHBoxLayout;

    buttonLayout->addWidget(deleteButton);
    buttonLayout->addWidget(refreshButton);
    buttonLayout->addWidget(clearButton);
    buttonLayout->addWidget(closeButton);

    // Load captured photos
    auto loadPhotos = [&]()
    {
        photoList->clear();

        QDir directory(imagesDir);

        QStringList filters;
        filters << "*.jpg" << "*.jpeg" << "*.png";

        QFileInfoList images =
                directory.entryInfoList(
                    filters,
                    QDir::Files,
                    QDir::Time);

        for (int i = 0; i < images.size(); i++)
        {
            QString path =
                    images[i].absoluteFilePath();

            QPixmap image(path);

            if (!image.isNull())
            {
                QPixmap thumbnail =
                        image.scaled(
                            160,
                            120,
                            Qt::KeepAspectRatio,
                            Qt::SmoothTransformation);

                QListWidgetItem *item =
                        new QListWidgetItem(
                            QIcon(thumbnail),
                            images[i].fileName());

                item->setData(Qt::UserRole, path);

                photoList->addItem(item);
            }
        }

        photoCount->setText(
            QString("Captured Photos: %1")
            .arg(photoList->count()));
    };

    // Load security events
    auto loadLogs = [&]()
    {
        QFile file(logFile);

        if (file.open(QIODevice::ReadOnly | QIODevice::Text))
        {
            QString data =
                    QString::fromUtf8(file.readAll());

            eventLogs->setPlainText(data);

            int totalEvents =
                    data.split('\n', Qt::SkipEmptyParts).size();

            logCount->setText(
                QString("Total Events: %1")
                .arg(totalEvents));

            file.close();
        }
        else
        {
            eventLogs->setPlainText(
                "No event log found.");

            logCount->setText("Total Events: 0");
        }
    };

    // Refresh gallery and logs
    auto refreshData = [&]()
    {
        loadPhotos();
        loadLogs();
    };

    // Delete selected photos
    QObject::connect(
        deleteButton,
        &QPushButton::clicked,
        [&]()
        {
            QList<QListWidgetItem *> selected =
                    photoList->selectedItems();

            if (selected.isEmpty())
            {
                QMessageBox::information(
                    &window,
                    "Cyber Guard",
                    "Please select photos first.");

                return;
            }

            QMessageBox::StandardButton answer =
                    QMessageBox::question(
                        &window,
                        "Confirm Delete",
                        "Are you sure you want to delete selected photos?",
                        QMessageBox::Yes | QMessageBox::No,
                        QMessageBox::No);

            if (answer == QMessageBox::Yes)
            {
                int deleted = 0;

                for (int i = 0; i < selected.size(); i++)
                {
                    QString path =
                            selected[i]->data(Qt::UserRole).toString();

                    if (QFile::remove(path))
                    {
                        deleted++;
                    }
                }

                refreshData();

                QMessageBox::information(
                    &window,
                    "Delete Result",
                    QString("%1 photo(s) deleted.")
                    .arg(deleted));
            }
        });

    // Refresh button
    QObject::connect(
        refreshButton,
        &QPushButton::clicked,
        refreshData);

    // Clear event logs
    QObject::connect(
        clearButton,
        &QPushButton::clicked,
        [&]()
        {
            QMessageBox::StandardButton answer =
                    QMessageBox::question(
                        &window,
                        "Clear Logs",
                        "Are you sure you want to clear all event logs?",
                        QMessageBox::Yes | QMessageBox::No,
                        QMessageBox::No);

            if (answer == QMessageBox::Yes)
            {
                QFile file(logFile);

                if (file.open(
                            QIODevice::WriteOnly |
                            QIODevice::Truncate |
                            QIODevice::Text))
                {
                    file.close();

                    loadLogs();

                    QMessageBox::information(
                        &window,
                        "Cyber Guard",
                        "Event logs cleared successfully.");
                }
                else
                {
                    QMessageBox::warning(
                        &window,
                        "Error",
                        "Could not clear event logs.");
                }
            }
        });

    // Close application
    QObject::connect(
        closeButton,
        &QPushButton::clicked,
        &window,
        &QDialog::accept);

    // Add everything to main window
    mainLayout->addWidget(title);
    mainLayout->addWidget(subtitle);
    mainLayout->addWidget(photoBox);
    mainLayout->addWidget(logBox);
    mainLayout->addLayout(buttonLayout);

    // Load data when application starts
    refreshData();

    window.show();

    return app.exec();
}
