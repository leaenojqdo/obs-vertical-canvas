#include "diagnostic-log.hpp"

#include <obs-module.h>

#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QMutex>
#include <QMutexLocker>
#include <QStandardPaths>

#include <cstdarg>
#include <cstdio>
#include <string>

namespace {
QMutex logMutex;
QString logFilePath;
constexpr qint64 MaxLogBytes = 4 * 1024 * 1024;

const char *levelName(int level)
{
	switch (level) {
	case LOG_ERROR:
		return "ERROR";
	case LOG_WARNING:
		return "WARNING";
	case LOG_INFO:
		return "INFO";
	case LOG_DEBUG:
		return "DEBUG";
	default:
		return "LOG";
	}
}

QString createLogPath()
{
	QString downloads = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
	if (downloads.isEmpty()) {
		downloads = QDir(QStandardPaths::writableLocation(QStandardPaths::HomeLocation)).filePath("Downloads");
	}

	QString directory = QDir(downloads).filePath("Multi-Output Canvas/logs");
	if (!QDir().mkpath(directory)) {
		// Keep diagnostics available on systems where Downloads is read-only
		// or redirected to an unavailable removable/network location.
		directory = QDir(QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation))
				    .filePath("logs");
		if (!QDir().mkpath(directory)) {
			return QString();
		}
	}

	// Retain only the ten newest logs created by this plugin.
	QDir logDirectory(directory);
	const QFileInfoList previousLogs =
		logDirectory.entryInfoList(QStringList() << "multi-output-canvas-*.log*", QDir::Files, QDir::Time);
	for (int i = 10; i < previousLogs.size(); ++i) {
		QFile::remove(previousLogs.at(i).absoluteFilePath());
	}

	const QString stamp = QDateTime::currentDateTime().toString("yyyyMMdd-HHmmss");
	const auto pid = QCoreApplication::applicationPid();
	return QDir(directory).filePath(QString("multi-output-canvas-%1-%2.log").arg(stamp).arg(pid));
}

void rotateLogIfNeeded(const QString &path)
{
	const QFileInfo info(path);
	if (!info.exists() || info.size() < MaxLogBytes) {
		return;
	}

	const QString oldest = path + ".3";
	const QString second = path + ".2";
	const QString first = path + ".1";
	QFile::remove(oldest);
	QFile::rename(second, oldest);
	QFile::rename(first, second);
	QFile::rename(path, first);
}
} // namespace

void multi_output_log(int log_level, const char *format, ...)
{
	char buffer[8192] = {};
	va_list args;
	va_start(args, format);
	vsnprintf(buffer, sizeof(buffer), format ? format : "", args);
	va_end(args);

	// Keep the ordinary OBS log as the primary diagnostic source too.
	blog(log_level, "%s", buffer);

	QMutexLocker locker(&logMutex);
	if (logFilePath.isEmpty()) {
		logFilePath = createLogPath();
		if (logFilePath.isEmpty()) {
			blog(LOG_WARNING,
			     "[Multi-Output Canvas] Could not create a diagnostic log in Downloads or the application data directory");
			return;
		}
		blog(LOG_INFO, "[Multi-Output Canvas] Detailed diagnostics: %s", logFilePath.toUtf8().constData());
	}

	rotateLogIfNeeded(logFilePath);
	QFile file(logFilePath);
	if (!file.open(QIODevice::WriteOnly | QIODevice::Append | QIODevice::Text)) {
		blog(LOG_WARNING, "[Multi-Output Canvas] Could not append to diagnostic log '%s': %s",
		     logFilePath.toUtf8().constData(), file.errorString().toUtf8().constData());
		return;
	}
	file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);

	const QString line = QString("[%1] [%2] %3\n")
				     .arg(QDateTime::currentDateTime().toString(Qt::ISODateWithMs),
					  QString::fromUtf8(levelName(log_level)),
					  QString::fromUtf8(buffer));
	file.write(line.toUtf8());
	file.flush();
}
