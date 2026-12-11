
#include <QCoreApplication>
#include <QProcess>
#include <QStringList>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QTextStream>
#include <QRegularExpression>

#include <opencv2/opencv.hpp>

static QString sharedDir =
        QDir::home().filePath("CyberGuardShared");

static QString imagesDir =
        sharedDir + "/captured_images";

static QString logFile =
        sharedDir + "/events.log";

// Save events
void saveEvent(QString type, QString details)
{
    QDir().mkpath(sharedDir);

    QFile file(logFile);

    if (file.open(QIODevice::Append | QIODevice::Text))
    {
        QTextStream out(&file);

        out << QDateTime::currentDateTime().toString(
                   "yyyy-MM-dd HH:mm:ss")
            << " | " << type
            << " | " << details << "\n";
    }
}

// Capture webcam photo
void capturePhoto(QString reason)
{
    QDir().mkpath(imagesDir);

    cv::VideoCapture camera(0, cv::CAP_V4L2);

    if (!camera.isOpened())
    {
        saveEvent("CAMERA ERROR", "Camera not available");
        return;
    }

    camera.set(cv::CAP_PROP_FRAME_WIDTH, 640);
    camera.set(cv::CAP_PROP_FRAME_HEIGHT, 480);

    cv::Mat frame;

    camera.read(frame);
    camera.release();

    if (frame.empty())
    {
        saveEvent("CAMERA ERROR", "Empty camera frame");
        return;
    }

    cv::putText(frame,
                "CYBER GUARD ALERT",
                cv::Point(10, 30),
                cv::FONT_HERSHEY_SIMPLEX,
                0.8,
                cv::Scalar(0, 0, 255),
                2);

    cv::putText(frame,
                reason.toStdString(),
                cv::Point(10, 60),
                cv::FONT_HERSHEY_SIMPLEX,
                0.6,
                cv::Scalar(0, 0, 255),
                2);

    QString fileName =
            imagesDir + "/intruder_" +
            QDateTime::currentDateTime().toString(
                "yyyy-MM-dd_HH-mm-ss-zzz") +
            ".jpg";

    if (cv::imwrite(fileName.toStdString(), frame))
    {
        saveEvent("PHOTO SAVED", fileName);
    }
    else
    {
        saveEvent("CAMERA ERROR", "Photo save failed");
    }
}

// Handle wrong password
void wrongPassword(QString details)
{
    saveEvent("WRONG PASSWORD", details);

    capturePhoto("WRONG PASSWORD");
}

// Handle wrong OTP
void wrongOTP(QString details)
{
    saveEvent("WRONG OTP", details);

    capturePhoto("WRONG OTP");
}

// Handle successful login
void successfulLogin(QString username)
{
    saveEvent("LOGIN SUCCESS", username);
}

// Analyze Linux journal lines
void checkLogin(QString line)
{
    static QRegularExpression passwordFail(
        R"(pam_unix\(([^:]+):auth\): authentication failure)");

    static QRegularExpression otpFail(
        "invalid verification code",
        QRegularExpression::CaseInsensitiveOption);

    static QRegularExpression loginSuccess(
        R"(pam_unix\(lightdm:session\): session opened for user (\S+?)\(uid)");

    QRegularExpressionMatch match;

    if ((match = passwordFail.match(line)).hasMatch())
    {
        QString username = "unknown";

        QRegularExpression userPattern(
            R"(\buser=(\S+))");

        QRegularExpressionMatch userMatch =
                userPattern.match(line);

        if (userMatch.hasMatch())
            username = userMatch.captured(1);

        wrongPassword(username);
    }
    else if (otpFail.match(line).hasMatch())
    {
        wrongOTP(line);
    }
    else if ((match = loginSuccess.match(line)).hasMatch())
    {
        successfulLogin(match.captured(1));
    }
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);

    QDir().mkpath(imagesDir);

    saveEvent("MONITOR STARTED",
              "Cyber Guard monitoring active");

    QProcess journal;

    QStringList arguments;

    arguments << "-f"
              << "-n" << "0"
              << "-o" << "cat"
              << "--no-pager";

    journal.start("journalctl", arguments);

    if (!journal.waitForStarted(5000))
    {
        saveEvent("ERROR",
                  "Journalctl could not start");

        return 1;
    }

    QByteArray buffer;

    QObject::connect(
        &journal,
        &QProcess::readyReadStandardOutput,
        [&]()
        {
            buffer += journal.readAllStandardOutput();

            int position;

            while ((position = buffer.indexOf('\n')) != -1)
            {
                QString line =
                        QString::fromUtf8(
                            buffer.left(position)).trimmed();

                buffer.remove(0, position + 1);

                if (!line.isEmpty())
                {
                    checkLogin(line);
                }
            }
        });

    QObject::connect(
        &journal,
        QOverload<int, QProcess::ExitStatus>::of(
            &QProcess::finished),
        [](int code, QProcess::ExitStatus)
        {
            saveEvent("MONITOR STOPPED",
                      QString("Exit code: %1").arg(code));

            QCoreApplication::exit(1);
        });

    return app.exec();
}
