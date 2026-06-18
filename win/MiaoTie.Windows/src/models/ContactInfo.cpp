#include "ContactInfo.h"
#include <QRegularExpression>

ContactInfo ContactInfo::parse(const QString &text)
{
    ContactInfo info;
    QStringList lines = text.split('\n', Qt::SkipEmptyParts);

    // Extract name (first non-empty line that doesn't look like phone/email)
    for (const auto &line : lines) {
        QString trimmed = line.trimmed();
        if (trimmed.isEmpty()) continue;

        QRegularExpression phone(R"(^\s*\+?\d[\d\s\-()]{6,})");
        QRegularExpression email(R"(^\s*[a-zA-Z0-9._%+-]+@)");
        if (!phone.match(trimmed).hasMatch() && !email.match(trimmed).hasMatch()) {
            info.fullName = trimmed;
            break;
        }
    }

    // Extract phone numbers
    QRegularExpression phoneRe(R"((\+?\d{1,3}[-.\s]?)?\(?\d{2,4}\)?[-.\s]?\d{3,4}[-.\s]?\d{3,6})");
    auto phoneMatches = phoneRe.globalMatch(text);
    while (phoneMatches.hasNext()) {
        auto m = phoneMatches.next();
        info.phoneNumbers.append(m.captured());
    }

    // Extract emails
    QRegularExpression emailRe(R"([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,})");
    auto emailMatches = emailRe.globalMatch(text);
    while (emailMatches.hasNext()) {
        auto m = emailMatches.next();
        info.emailAddresses.append(m.captured());
    }

    return info;
}

ContactInfo ContactInfo::parseVCard(const QString &vcard)
{
    ContactInfo info;
    QStringList lines = vcard.split('\n', Qt::SkipEmptyParts);

    for (const auto &line : lines) {
        QString trimmed = line.trimmed();
        if (trimmed.startsWith("FN:") || trimmed.startsWith("FN;")) {
            int idx = trimmed.indexOf(':');
            if (idx >= 0) info.fullName = trimmed.mid(idx + 1);
        } else if (trimmed.startsWith("TEL")) {
            int idx = trimmed.lastIndexOf(':');
            if (idx >= 0) info.phoneNumbers.append(trimmed.mid(idx + 1));
        } else if (trimmed.startsWith("EMAIL")) {
            int idx = trimmed.lastIndexOf(':');
            if (idx >= 0) info.emailAddresses.append(trimmed.mid(idx + 1));
        } else if (trimmed.startsWith("ORG:")) {
            int idx = trimmed.indexOf(':');
            if (idx >= 0) info.organization = trimmed.mid(idx + 1);
        } else if (trimmed.startsWith("TITLE:")) {
            int idx = trimmed.indexOf(':');
            if (idx >= 0) info.title = trimmed.mid(idx + 1);
        } else if (trimmed.startsWith("ADR")) {
            int idx = trimmed.lastIndexOf(':');
            if (idx >= 0) info.addresses.append(trimmed.mid(idx + 1));
        }
    }

    return info;
}
