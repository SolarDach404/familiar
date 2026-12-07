CREATE TABLE `account` (
  `uid`             TEXT PRIMARY KEY,
  `created`         TEXT,
  `modified`        TEXT,
  `title`           TEXT,
  `icon`            TEXT,
  `color`           INTEGER,
  `currencyCode`    TEXT,
  `comment`         TEXT,
  `ignoreInBalance` INTEGER,
  `isActive`        INTEGER,
  `isRemoved`       INTEGER,
  `position`        INTEGER
, isArchived INTEGER NOT NULL DEFAULT 0, isFavorite INTEGER NOT NULL DEFAULT 0);
CREATE TABLE `account_balance` (
  `uid`   TEXT PRIMARY KEY,
  `value` INTEGER
);
CREATE TABLE android_metadata (locale TEXT);
CREATE TABLE app_notifications_data (
  id           INTEGER PRIMARY KEY, 
  created      TEXT, 
  scheduled    TEXT, 
  entityType   TEXT, 
  entityId     TEXT
);
CREATE TABLE app_notifications_settings (
  key   TEXT PRIMARY KEY,
  value TEXT,
  type  TEXT
);
CREATE TABLE category (
  uid            TEXT PRIMARY KEY,
  created        TEXT,
  modified       TEXT,
  title          TEXT,
  type           TEXT,
  icon           TEXT,
  color          INTEGER,
  useCount       INTEGER,
  lastUse        TEXT,
  isRemoved      INTEGER,
  limitAmount    INTEGER,
  position       INTEGER
, isArchived INTEGER NOT NULL DEFAULT 0);
CREATE TABLE colors (
      uid       TEXT PRIMARY KEY,
      created   TEXT,
      modified  TEXT,
      color     INTEGER,
      lastUsed  INTEGER,
      isRemoved INTEGER
    );
CREATE TABLE in_remote_settings (
  key   TEXT  PRIMARY KEY,
  value TEXT, 
  type  TEXT
);
CREATE TABLE rates (
  fromCurrencyCode      TEXT,
  toCurrencyCode        TEXT,
  modified              TEXT,
  value                 NUMERIC,
  PRIMARY KEY (fromCurrencyCode, toCurrencyCode)
);
CREATE TABLE regular_payment_period (
  uid                      TEXT PRIMARY KEY,
  created                  TEXT,
  modified                 TEXT,
  isRemoved                INTEGER,
  startDate                TEXT,
  endDate                  TEXT,
  lastTransactionDate      TEXT
);
CREATE TABLE reminding (
      uid                      TEXT PRIMARY KEY,
      created                  TEXT,
      modified                 TEXT,
      title                    TEXT,
      text                     TEXT,
      period                   TEXT,
      transactionType          TEXT,
      startDate                TEXT,
      time                     TEXT,
      standardUid              TEXT,
      enabled                  INTEGER,
      isRemoved                INTEGER,
      amount                   INTEGER,
      remindingType            TEXT,
      endDate                  TEXT,
      addAutomatically         INTEGER,
      customPeriodData         TEXT
    );
CREATE TABLE `sync_action` (
  `primaryKey`  TEXT NOT NULL PRIMARY KEY,
  `usn`         INTEGER, 
  `entityUid`   TEXT, 
  `entityType`  TEXT, 
  `date`        INTEGER, 
  `type`        TEXT, 
  `fieldName`   TEXT, 
  `fieldValue`  TEXT, 
  `valueType`   TEXT
);
CREATE TABLE `sync_data` (
  `key`   TEXT  PRIMARY KEY,
  `value` TEXT,
  `type`  TEXT
);
CREATE TABLE `sync_file` (
  `uid` TEXT PRIMARY KEY,
  `fileType` TEXT,
  `remotePath` TEXT,
  `localPath` TEXT,
  `created` TEXT,
  `modified` TEXT,
  `exist` INTEGER,
  `isRemoved` INTEGER
);
CREATE TABLE `sync_link` (
  `entityType`  TEXT,
  `entityUid`   TEXT,
  `otherType`   TEXT,
  `otherUid`    TEXT,
  `modified`    TEXT,
  `isRemoved`   INTEGER,
  PRIMARY KEY (`entityType`, `entityUid`, `otherType`, `otherUid`)
);
CREATE TABLE `sync_persistent` (
  `key`   TEXT PRIMARY KEY,
  `value` TEXT,
  `type`  TEXT
);
CREATE TABLE syncable_settings (
      uid       TEXT PRIMARY KEY,
      created   TEXT,
      modified  TEXT,
      value     TEXT,
      type      TEXT,
      isRemoved INTEGER
    );
CREATE TABLE tag (
  uid                      TEXT PRIMARY KEY,
  created                  TEXT,
  modified                 TEXT,
  isRemoved                INTEGER,
  name                     TEXT,
  useCount                 INTEGER,
  lastUse                  TEXT
);
CREATE TABLE `transaction` (
  `uid`                      TEXT PRIMARY KEY,
  `created`                  TEXT,
  `modified`                 TEXT,
  `type`                     TEXT,
  `amountInDefaultCurrency`  INTEGER,
  `amountInRealCurrency`     INTEGER,
  `realCurrencyCode`         TEXT,
  `amountInAccountCurrency`  INTEGER,
  `accountCurrencyCode`      TEXT,
  `date`                     TEXT,
  `comment`                  TEXT,
  `v`                        INTEGER,
  `isRemoved`                INTEGER
);
CREATE TABLE `transfer` (
  `uid`              TEXT PRIMARY KEY,
  `created`          TEXT,
  `modified`         TEXT,
  `fromAmount`       INTEGER,
  `fromCurrencyCode` TEXT,
  `toAmount`         INTEGER,
  `toCurrencyCode`   TEXT,
  `date`             TEXT,
  `comment`          TEXT,
  `isRemoved`        INTEGER
);
CREATE TABLE user (
  key   TEXT  PRIMARY KEY,
  value TEXT, 
  type  TEXT
);
CREATE TABLE user_profile (
  key   TEXT  PRIMARY KEY,
  value TEXT, 
  type  TEXT
);
