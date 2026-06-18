#pragma once

#include <QString>
#include <QStringList>

struct ContactInfo
{
    QString fullName;
    QStringList phoneNumbers;
    QStringList emailAddresses;
    QStringList addresses;
    QString organization;
    QString title;

    bool isValid() const {
        return !fullName.isEmpty() || !phoneNumbers.isEmpty() || !emailAddresses.isEmpty();
    }

    static ContactInfo parse(const QString &text);
    static ContactInfo parseVCard(const QString &vcard);
};
