// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'resource_database.dart';

// ignore_for_file: type=lint
class $ResourceTableTable extends ResourceTable
    with TableInfo<$ResourceTableTable, ResourceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ResourceTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resourceTypeMeta = const VerificationMeta(
    'resourceType',
  );
  @override
  late final GeneratedColumn<String> resourceType = GeneratedColumn<String>(
    'resource_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverStateMeta = const VerificationMeta(
    'serverState',
  );
  @override
  late final GeneratedColumn<String> serverState = GeneratedColumn<String>(
    'server_state',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _installStateMeta = const VerificationMeta(
    'installState',
  );
  @override
  late final GeneratedColumn<String> installState = GeneratedColumn<String>(
    'install_state',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverUpdatedAtMeta = const VerificationMeta(
    'serverUpdatedAt',
  );
  @override
  late final GeneratedColumn<String> serverUpdatedAt = GeneratedColumn<String>(
    'server_updated_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _localUpdatedAtMeta = const VerificationMeta(
    'localUpdatedAt',
  );
  @override
  late final GeneratedColumn<String> localUpdatedAt = GeneratedColumn<String>(
    'local_updated_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha_256',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resourceNameMeta = const VerificationMeta(
    'resourceName',
  );
  @override
  late final GeneratedColumn<String> resourceName = GeneratedColumn<String>(
    'resource_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _creatorNameMeta = const VerificationMeta(
    'creatorName',
  );
  @override
  late final GeneratedColumn<String> creatorName = GeneratedColumn<String>(
    'creator_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _depthMeta = const VerificationMeta('depth');
  @override
  late final GeneratedColumn<int> depth = GeneratedColumn<int>(
    'depth',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _langCodeMeta = const VerificationMeta(
    'langCode',
  );
  @override
  late final GeneratedColumn<String> langCode = GeneratedColumn<String>(
    'lang_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    resourceType,
    serverState,
    installState,
    serverUpdatedAt,
    localUpdatedAt,
    sha256,
    size,
    url,
    resourceName,
    creatorName,
    depth,
    langCode,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'resource';
  @override
  VerificationContext validateIntegrity(
    Insertable<ResourceRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('resource_type')) {
      context.handle(
        _resourceTypeMeta,
        resourceType.isAcceptableOrUnknown(
          data['resource_type']!,
          _resourceTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_resourceTypeMeta);
    }
    if (data.containsKey('server_state')) {
      context.handle(
        _serverStateMeta,
        serverState.isAcceptableOrUnknown(
          data['server_state']!,
          _serverStateMeta,
        ),
      );
    }
    if (data.containsKey('install_state')) {
      context.handle(
        _installStateMeta,
        installState.isAcceptableOrUnknown(
          data['install_state']!,
          _installStateMeta,
        ),
      );
    }
    if (data.containsKey('server_updated_at')) {
      context.handle(
        _serverUpdatedAtMeta,
        serverUpdatedAt.isAcceptableOrUnknown(
          data['server_updated_at']!,
          _serverUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('local_updated_at')) {
      context.handle(
        _localUpdatedAtMeta,
        localUpdatedAt.isAcceptableOrUnknown(
          data['local_updated_at']!,
          _localUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('sha_256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha_256']!, _sha256Meta),
      );
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    }
    if (data.containsKey('resource_name')) {
      context.handle(
        _resourceNameMeta,
        resourceName.isAcceptableOrUnknown(
          data['resource_name']!,
          _resourceNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_resourceNameMeta);
    }
    if (data.containsKey('creator_name')) {
      context.handle(
        _creatorNameMeta,
        creatorName.isAcceptableOrUnknown(
          data['creator_name']!,
          _creatorNameMeta,
        ),
      );
    }
    if (data.containsKey('depth')) {
      context.handle(
        _depthMeta,
        depth.isAcceptableOrUnknown(data['depth']!, _depthMeta),
      );
    } else if (isInserting) {
      context.missing(_depthMeta);
    }
    if (data.containsKey('lang_code')) {
      context.handle(
        _langCodeMeta,
        langCode.isAcceptableOrUnknown(data['lang_code']!, _langCodeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ResourceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ResourceRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      resourceType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resource_type'],
      )!,
      serverState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_state'],
      ),
      installState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}install_state'],
      ),
      serverUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_updated_at'],
      ),
      localUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_updated_at'],
      ),
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha_256'],
      ),
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      ),
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      ),
      resourceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resource_name'],
      )!,
      creatorName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}creator_name'],
      ),
      depth: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}depth'],
      )!,
      langCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lang_code'],
      ),
    );
  }

  @override
  $ResourceTableTable createAlias(String alias) {
    return $ResourceTableTable(attachedDatabase, alias);
  }
}

class ResourceRow extends DataClass implements Insertable<ResourceRow> {
  final String id;
  final String resourceType;
  final String? serverState;
  final String? installState;
  final String? serverUpdatedAt;
  final String? localUpdatedAt;
  final String? sha256;
  final int? size;
  final String? url;
  final String resourceName;
  final String? creatorName;
  final int depth;
  final String? langCode;
  const ResourceRow({
    required this.id,
    required this.resourceType,
    this.serverState,
    this.installState,
    this.serverUpdatedAt,
    this.localUpdatedAt,
    this.sha256,
    this.size,
    this.url,
    required this.resourceName,
    this.creatorName,
    required this.depth,
    this.langCode,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['resource_type'] = Variable<String>(resourceType);
    if (!nullToAbsent || serverState != null) {
      map['server_state'] = Variable<String>(serverState);
    }
    if (!nullToAbsent || installState != null) {
      map['install_state'] = Variable<String>(installState);
    }
    if (!nullToAbsent || serverUpdatedAt != null) {
      map['server_updated_at'] = Variable<String>(serverUpdatedAt);
    }
    if (!nullToAbsent || localUpdatedAt != null) {
      map['local_updated_at'] = Variable<String>(localUpdatedAt);
    }
    if (!nullToAbsent || sha256 != null) {
      map['sha_256'] = Variable<String>(sha256);
    }
    if (!nullToAbsent || size != null) {
      map['size'] = Variable<int>(size);
    }
    if (!nullToAbsent || url != null) {
      map['url'] = Variable<String>(url);
    }
    map['resource_name'] = Variable<String>(resourceName);
    if (!nullToAbsent || creatorName != null) {
      map['creator_name'] = Variable<String>(creatorName);
    }
    map['depth'] = Variable<int>(depth);
    if (!nullToAbsent || langCode != null) {
      map['lang_code'] = Variable<String>(langCode);
    }
    return map;
  }

  ResourceTableCompanion toCompanion(bool nullToAbsent) {
    return ResourceTableCompanion(
      id: Value(id),
      resourceType: Value(resourceType),
      serverState: serverState == null && nullToAbsent
          ? const Value.absent()
          : Value(serverState),
      installState: installState == null && nullToAbsent
          ? const Value.absent()
          : Value(installState),
      serverUpdatedAt: serverUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(serverUpdatedAt),
      localUpdatedAt: localUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(localUpdatedAt),
      sha256: sha256 == null && nullToAbsent
          ? const Value.absent()
          : Value(sha256),
      size: size == null && nullToAbsent ? const Value.absent() : Value(size),
      url: url == null && nullToAbsent ? const Value.absent() : Value(url),
      resourceName: Value(resourceName),
      creatorName: creatorName == null && nullToAbsent
          ? const Value.absent()
          : Value(creatorName),
      depth: Value(depth),
      langCode: langCode == null && nullToAbsent
          ? const Value.absent()
          : Value(langCode),
    );
  }

  factory ResourceRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ResourceRow(
      id: serializer.fromJson<String>(json['id']),
      resourceType: serializer.fromJson<String>(json['resourceType']),
      serverState: serializer.fromJson<String?>(json['serverState']),
      installState: serializer.fromJson<String?>(json['installState']),
      serverUpdatedAt: serializer.fromJson<String?>(json['serverUpdatedAt']),
      localUpdatedAt: serializer.fromJson<String?>(json['localUpdatedAt']),
      sha256: serializer.fromJson<String?>(json['sha256']),
      size: serializer.fromJson<int?>(json['size']),
      url: serializer.fromJson<String?>(json['url']),
      resourceName: serializer.fromJson<String>(json['resourceName']),
      creatorName: serializer.fromJson<String?>(json['creatorName']),
      depth: serializer.fromJson<int>(json['depth']),
      langCode: serializer.fromJson<String?>(json['langCode']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'resourceType': serializer.toJson<String>(resourceType),
      'serverState': serializer.toJson<String?>(serverState),
      'installState': serializer.toJson<String?>(installState),
      'serverUpdatedAt': serializer.toJson<String?>(serverUpdatedAt),
      'localUpdatedAt': serializer.toJson<String?>(localUpdatedAt),
      'sha256': serializer.toJson<String?>(sha256),
      'size': serializer.toJson<int?>(size),
      'url': serializer.toJson<String?>(url),
      'resourceName': serializer.toJson<String>(resourceName),
      'creatorName': serializer.toJson<String?>(creatorName),
      'depth': serializer.toJson<int>(depth),
      'langCode': serializer.toJson<String?>(langCode),
    };
  }

  ResourceRow copyWith({
    String? id,
    String? resourceType,
    Value<String?> serverState = const Value.absent(),
    Value<String?> installState = const Value.absent(),
    Value<String?> serverUpdatedAt = const Value.absent(),
    Value<String?> localUpdatedAt = const Value.absent(),
    Value<String?> sha256 = const Value.absent(),
    Value<int?> size = const Value.absent(),
    Value<String?> url = const Value.absent(),
    String? resourceName,
    Value<String?> creatorName = const Value.absent(),
    int? depth,
    Value<String?> langCode = const Value.absent(),
  }) => ResourceRow(
    id: id ?? this.id,
    resourceType: resourceType ?? this.resourceType,
    serverState: serverState.present ? serverState.value : this.serverState,
    installState: installState.present ? installState.value : this.installState,
    serverUpdatedAt: serverUpdatedAt.present
        ? serverUpdatedAt.value
        : this.serverUpdatedAt,
    localUpdatedAt: localUpdatedAt.present
        ? localUpdatedAt.value
        : this.localUpdatedAt,
    sha256: sha256.present ? sha256.value : this.sha256,
    size: size.present ? size.value : this.size,
    url: url.present ? url.value : this.url,
    resourceName: resourceName ?? this.resourceName,
    creatorName: creatorName.present ? creatorName.value : this.creatorName,
    depth: depth ?? this.depth,
    langCode: langCode.present ? langCode.value : this.langCode,
  );
  ResourceRow copyWithCompanion(ResourceTableCompanion data) {
    return ResourceRow(
      id: data.id.present ? data.id.value : this.id,
      resourceType: data.resourceType.present
          ? data.resourceType.value
          : this.resourceType,
      serverState: data.serverState.present
          ? data.serverState.value
          : this.serverState,
      installState: data.installState.present
          ? data.installState.value
          : this.installState,
      serverUpdatedAt: data.serverUpdatedAt.present
          ? data.serverUpdatedAt.value
          : this.serverUpdatedAt,
      localUpdatedAt: data.localUpdatedAt.present
          ? data.localUpdatedAt.value
          : this.localUpdatedAt,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      size: data.size.present ? data.size.value : this.size,
      url: data.url.present ? data.url.value : this.url,
      resourceName: data.resourceName.present
          ? data.resourceName.value
          : this.resourceName,
      creatorName: data.creatorName.present
          ? data.creatorName.value
          : this.creatorName,
      depth: data.depth.present ? data.depth.value : this.depth,
      langCode: data.langCode.present ? data.langCode.value : this.langCode,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ResourceRow(')
          ..write('id: $id, ')
          ..write('resourceType: $resourceType, ')
          ..write('serverState: $serverState, ')
          ..write('installState: $installState, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('sha256: $sha256, ')
          ..write('size: $size, ')
          ..write('url: $url, ')
          ..write('resourceName: $resourceName, ')
          ..write('creatorName: $creatorName, ')
          ..write('depth: $depth, ')
          ..write('langCode: $langCode')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    resourceType,
    serverState,
    installState,
    serverUpdatedAt,
    localUpdatedAt,
    sha256,
    size,
    url,
    resourceName,
    creatorName,
    depth,
    langCode,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ResourceRow &&
          other.id == this.id &&
          other.resourceType == this.resourceType &&
          other.serverState == this.serverState &&
          other.installState == this.installState &&
          other.serverUpdatedAt == this.serverUpdatedAt &&
          other.localUpdatedAt == this.localUpdatedAt &&
          other.sha256 == this.sha256 &&
          other.size == this.size &&
          other.url == this.url &&
          other.resourceName == this.resourceName &&
          other.creatorName == this.creatorName &&
          other.depth == this.depth &&
          other.langCode == this.langCode);
}

class ResourceTableCompanion extends UpdateCompanion<ResourceRow> {
  final Value<String> id;
  final Value<String> resourceType;
  final Value<String?> serverState;
  final Value<String?> installState;
  final Value<String?> serverUpdatedAt;
  final Value<String?> localUpdatedAt;
  final Value<String?> sha256;
  final Value<int?> size;
  final Value<String?> url;
  final Value<String> resourceName;
  final Value<String?> creatorName;
  final Value<int> depth;
  final Value<String?> langCode;
  final Value<int> rowid;
  const ResourceTableCompanion({
    this.id = const Value.absent(),
    this.resourceType = const Value.absent(),
    this.serverState = const Value.absent(),
    this.installState = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.size = const Value.absent(),
    this.url = const Value.absent(),
    this.resourceName = const Value.absent(),
    this.creatorName = const Value.absent(),
    this.depth = const Value.absent(),
    this.langCode = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ResourceTableCompanion.insert({
    required String id,
    required String resourceType,
    this.serverState = const Value.absent(),
    this.installState = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.size = const Value.absent(),
    this.url = const Value.absent(),
    required String resourceName,
    this.creatorName = const Value.absent(),
    required int depth,
    this.langCode = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       resourceType = Value(resourceType),
       resourceName = Value(resourceName),
       depth = Value(depth);
  static Insertable<ResourceRow> custom({
    Expression<String>? id,
    Expression<String>? resourceType,
    Expression<String>? serverState,
    Expression<String>? installState,
    Expression<String>? serverUpdatedAt,
    Expression<String>? localUpdatedAt,
    Expression<String>? sha256,
    Expression<int>? size,
    Expression<String>? url,
    Expression<String>? resourceName,
    Expression<String>? creatorName,
    Expression<int>? depth,
    Expression<String>? langCode,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (resourceType != null) 'resource_type': resourceType,
      if (serverState != null) 'server_state': serverState,
      if (installState != null) 'install_state': installState,
      if (serverUpdatedAt != null) 'server_updated_at': serverUpdatedAt,
      if (localUpdatedAt != null) 'local_updated_at': localUpdatedAt,
      if (sha256 != null) 'sha_256': sha256,
      if (size != null) 'size': size,
      if (url != null) 'url': url,
      if (resourceName != null) 'resource_name': resourceName,
      if (creatorName != null) 'creator_name': creatorName,
      if (depth != null) 'depth': depth,
      if (langCode != null) 'lang_code': langCode,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ResourceTableCompanion copyWith({
    Value<String>? id,
    Value<String>? resourceType,
    Value<String?>? serverState,
    Value<String?>? installState,
    Value<String?>? serverUpdatedAt,
    Value<String?>? localUpdatedAt,
    Value<String?>? sha256,
    Value<int?>? size,
    Value<String?>? url,
    Value<String>? resourceName,
    Value<String?>? creatorName,
    Value<int>? depth,
    Value<String?>? langCode,
    Value<int>? rowid,
  }) {
    return ResourceTableCompanion(
      id: id ?? this.id,
      resourceType: resourceType ?? this.resourceType,
      serverState: serverState ?? this.serverState,
      installState: installState ?? this.installState,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
      sha256: sha256 ?? this.sha256,
      size: size ?? this.size,
      url: url ?? this.url,
      resourceName: resourceName ?? this.resourceName,
      creatorName: creatorName ?? this.creatorName,
      depth: depth ?? this.depth,
      langCode: langCode ?? this.langCode,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (resourceType.present) {
      map['resource_type'] = Variable<String>(resourceType.value);
    }
    if (serverState.present) {
      map['server_state'] = Variable<String>(serverState.value);
    }
    if (installState.present) {
      map['install_state'] = Variable<String>(installState.value);
    }
    if (serverUpdatedAt.present) {
      map['server_updated_at'] = Variable<String>(serverUpdatedAt.value);
    }
    if (localUpdatedAt.present) {
      map['local_updated_at'] = Variable<String>(localUpdatedAt.value);
    }
    if (sha256.present) {
      map['sha_256'] = Variable<String>(sha256.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (resourceName.present) {
      map['resource_name'] = Variable<String>(resourceName.value);
    }
    if (creatorName.present) {
      map['creator_name'] = Variable<String>(creatorName.value);
    }
    if (depth.present) {
      map['depth'] = Variable<int>(depth.value);
    }
    if (langCode.present) {
      map['lang_code'] = Variable<String>(langCode.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ResourceTableCompanion(')
          ..write('id: $id, ')
          ..write('resourceType: $resourceType, ')
          ..write('serverState: $serverState, ')
          ..write('installState: $installState, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('sha256: $sha256, ')
          ..write('size: $size, ')
          ..write('url: $url, ')
          ..write('resourceName: $resourceName, ')
          ..write('creatorName: $creatorName, ')
          ..write('depth: $depth, ')
          ..write('langCode: $langCode, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LanguageTableTable extends LanguageTable
    with TableInfo<$LanguageTableTable, LanguageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LanguageTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _textDirectionMeta = const VerificationMeta(
    'textDirection',
  );
  @override
  late final GeneratedColumn<String> textDirection = GeneratedColumn<String>(
    'text_direction',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [code, name, textDirection];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'languages';
  @override
  VerificationContext validateIntegrity(
    Insertable<LanguageRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('text_direction')) {
      context.handle(
        _textDirectionMeta,
        textDirection.isAcceptableOrUnknown(
          data['text_direction']!,
          _textDirectionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_textDirectionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code};
  @override
  LanguageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LanguageRow(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      textDirection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text_direction'],
      )!,
    );
  }

  @override
  $LanguageTableTable createAlias(String alias) {
    return $LanguageTableTable(attachedDatabase, alias);
  }
}

class LanguageRow extends DataClass implements Insertable<LanguageRow> {
  final String code;
  final String name;
  final String textDirection;
  const LanguageRow({
    required this.code,
    required this.name,
    required this.textDirection,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    map['name'] = Variable<String>(name);
    map['text_direction'] = Variable<String>(textDirection);
    return map;
  }

  LanguageTableCompanion toCompanion(bool nullToAbsent) {
    return LanguageTableCompanion(
      code: Value(code),
      name: Value(name),
      textDirection: Value(textDirection),
    );
  }

  factory LanguageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LanguageRow(
      code: serializer.fromJson<String>(json['code']),
      name: serializer.fromJson<String>(json['name']),
      textDirection: serializer.fromJson<String>(json['textDirection']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'name': serializer.toJson<String>(name),
      'textDirection': serializer.toJson<String>(textDirection),
    };
  }

  LanguageRow copyWith({String? code, String? name, String? textDirection}) =>
      LanguageRow(
        code: code ?? this.code,
        name: name ?? this.name,
        textDirection: textDirection ?? this.textDirection,
      );
  LanguageRow copyWithCompanion(LanguageTableCompanion data) {
    return LanguageRow(
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      textDirection: data.textDirection.present
          ? data.textDirection.value
          : this.textDirection,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LanguageRow(')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('textDirection: $textDirection')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(code, name, textDirection);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LanguageRow &&
          other.code == this.code &&
          other.name == this.name &&
          other.textDirection == this.textDirection);
}

class LanguageTableCompanion extends UpdateCompanion<LanguageRow> {
  final Value<String> code;
  final Value<String> name;
  final Value<String> textDirection;
  final Value<int> rowid;
  const LanguageTableCompanion({
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.textDirection = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LanguageTableCompanion.insert({
    required String code,
    required String name,
    required String textDirection,
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       name = Value(name),
       textDirection = Value(textDirection);
  static Insertable<LanguageRow> custom({
    Expression<String>? code,
    Expression<String>? name,
    Expression<String>? textDirection,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (textDirection != null) 'text_direction': textDirection,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LanguageTableCompanion copyWith({
    Value<String>? code,
    Value<String>? name,
    Value<String>? textDirection,
    Value<int>? rowid,
  }) {
    return LanguageTableCompanion(
      code: code ?? this.code,
      name: name ?? this.name,
      textDirection: textDirection ?? this.textDirection,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (textDirection.present) {
      map['text_direction'] = Variable<String>(textDirection.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LanguageTableCompanion(')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('textDirection: $textDirection, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ResourceDatabase extends GeneratedDatabase {
  _$ResourceDatabase(QueryExecutor e) : super(e);
  $ResourceDatabaseManager get managers => $ResourceDatabaseManager(this);
  late final $ResourceTableTable resourceTable = $ResourceTableTable(this);
  late final $LanguageTableTable languageTable = $LanguageTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    resourceTable,
    languageTable,
  ];
}

typedef $$ResourceTableTableCreateCompanionBuilder =
    ResourceTableCompanion Function({
      required String id,
      required String resourceType,
      Value<String?> serverState,
      Value<String?> installState,
      Value<String?> serverUpdatedAt,
      Value<String?> localUpdatedAt,
      Value<String?> sha256,
      Value<int?> size,
      Value<String?> url,
      required String resourceName,
      Value<String?> creatorName,
      required int depth,
      Value<String?> langCode,
      Value<int> rowid,
    });
typedef $$ResourceTableTableUpdateCompanionBuilder =
    ResourceTableCompanion Function({
      Value<String> id,
      Value<String> resourceType,
      Value<String?> serverState,
      Value<String?> installState,
      Value<String?> serverUpdatedAt,
      Value<String?> localUpdatedAt,
      Value<String?> sha256,
      Value<int?> size,
      Value<String?> url,
      Value<String> resourceName,
      Value<String?> creatorName,
      Value<int> depth,
      Value<String?> langCode,
      Value<int> rowid,
    });

class $$ResourceTableTableFilterComposer
    extends Composer<_$ResourceDatabase, $ResourceTableTable> {
  $$ResourceTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resourceType => $composableBuilder(
    column: $table.resourceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverState => $composableBuilder(
    column: $table.serverState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get installState => $composableBuilder(
    column: $table.installState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localUpdatedAt => $composableBuilder(
    column: $table.localUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resourceName => $composableBuilder(
    column: $table.resourceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get creatorName => $composableBuilder(
    column: $table.creatorName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get depth => $composableBuilder(
    column: $table.depth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get langCode => $composableBuilder(
    column: $table.langCode,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ResourceTableTableOrderingComposer
    extends Composer<_$ResourceDatabase, $ResourceTableTable> {
  $$ResourceTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resourceType => $composableBuilder(
    column: $table.resourceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverState => $composableBuilder(
    column: $table.serverState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get installState => $composableBuilder(
    column: $table.installState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localUpdatedAt => $composableBuilder(
    column: $table.localUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resourceName => $composableBuilder(
    column: $table.resourceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get creatorName => $composableBuilder(
    column: $table.creatorName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get depth => $composableBuilder(
    column: $table.depth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get langCode => $composableBuilder(
    column: $table.langCode,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ResourceTableTableAnnotationComposer
    extends Composer<_$ResourceDatabase, $ResourceTableTable> {
  $$ResourceTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get resourceType => $composableBuilder(
    column: $table.resourceType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serverState => $composableBuilder(
    column: $table.serverState,
    builder: (column) => column,
  );

  GeneratedColumn<String> get installState => $composableBuilder(
    column: $table.installState,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get localUpdatedAt => $composableBuilder(
    column: $table.localUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get resourceName => $composableBuilder(
    column: $table.resourceName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get creatorName => $composableBuilder(
    column: $table.creatorName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get depth =>
      $composableBuilder(column: $table.depth, builder: (column) => column);

  GeneratedColumn<String> get langCode =>
      $composableBuilder(column: $table.langCode, builder: (column) => column);
}

class $$ResourceTableTableTableManager
    extends
        RootTableManager<
          _$ResourceDatabase,
          $ResourceTableTable,
          ResourceRow,
          $$ResourceTableTableFilterComposer,
          $$ResourceTableTableOrderingComposer,
          $$ResourceTableTableAnnotationComposer,
          $$ResourceTableTableCreateCompanionBuilder,
          $$ResourceTableTableUpdateCompanionBuilder,
          (
            ResourceRow,
            BaseReferences<
              _$ResourceDatabase,
              $ResourceTableTable,
              ResourceRow
            >,
          ),
          ResourceRow,
          PrefetchHooks Function()
        > {
  $$ResourceTableTableTableManager(
    _$ResourceDatabase db,
    $ResourceTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ResourceTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ResourceTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ResourceTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> resourceType = const Value.absent(),
                Value<String?> serverState = const Value.absent(),
                Value<String?> installState = const Value.absent(),
                Value<String?> serverUpdatedAt = const Value.absent(),
                Value<String?> localUpdatedAt = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<int?> size = const Value.absent(),
                Value<String?> url = const Value.absent(),
                Value<String> resourceName = const Value.absent(),
                Value<String?> creatorName = const Value.absent(),
                Value<int> depth = const Value.absent(),
                Value<String?> langCode = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ResourceTableCompanion(
                id: id,
                resourceType: resourceType,
                serverState: serverState,
                installState: installState,
                serverUpdatedAt: serverUpdatedAt,
                localUpdatedAt: localUpdatedAt,
                sha256: sha256,
                size: size,
                url: url,
                resourceName: resourceName,
                creatorName: creatorName,
                depth: depth,
                langCode: langCode,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String resourceType,
                Value<String?> serverState = const Value.absent(),
                Value<String?> installState = const Value.absent(),
                Value<String?> serverUpdatedAt = const Value.absent(),
                Value<String?> localUpdatedAt = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<int?> size = const Value.absent(),
                Value<String?> url = const Value.absent(),
                required String resourceName,
                Value<String?> creatorName = const Value.absent(),
                required int depth,
                Value<String?> langCode = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ResourceTableCompanion.insert(
                id: id,
                resourceType: resourceType,
                serverState: serverState,
                installState: installState,
                serverUpdatedAt: serverUpdatedAt,
                localUpdatedAt: localUpdatedAt,
                sha256: sha256,
                size: size,
                url: url,
                resourceName: resourceName,
                creatorName: creatorName,
                depth: depth,
                langCode: langCode,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ResourceTableTable, ResourceRow>(table),
                  BaseReferences<
                    _$ResourceDatabase,
                    $ResourceTableTable,
                    ResourceRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ResourceTableTableProcessedTableManager =
    ProcessedTableManager<
      _$ResourceDatabase,
      $ResourceTableTable,
      ResourceRow,
      $$ResourceTableTableFilterComposer,
      $$ResourceTableTableOrderingComposer,
      $$ResourceTableTableAnnotationComposer,
      $$ResourceTableTableCreateCompanionBuilder,
      $$ResourceTableTableUpdateCompanionBuilder,
      (
        ResourceRow,
        BaseReferences<_$ResourceDatabase, $ResourceTableTable, ResourceRow>,
      ),
      ResourceRow,
      PrefetchHooks Function()
    >;
typedef $$LanguageTableTableCreateCompanionBuilder =
    LanguageTableCompanion Function({
      required String code,
      required String name,
      required String textDirection,
      Value<int> rowid,
    });
typedef $$LanguageTableTableUpdateCompanionBuilder =
    LanguageTableCompanion Function({
      Value<String> code,
      Value<String> name,
      Value<String> textDirection,
      Value<int> rowid,
    });

class $$LanguageTableTableFilterComposer
    extends Composer<_$ResourceDatabase, $LanguageTableTable> {
  $$LanguageTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get textDirection => $composableBuilder(
    column: $table.textDirection,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LanguageTableTableOrderingComposer
    extends Composer<_$ResourceDatabase, $LanguageTableTable> {
  $$LanguageTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get textDirection => $composableBuilder(
    column: $table.textDirection,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LanguageTableTableAnnotationComposer
    extends Composer<_$ResourceDatabase, $LanguageTableTable> {
  $$LanguageTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get textDirection => $composableBuilder(
    column: $table.textDirection,
    builder: (column) => column,
  );
}

class $$LanguageTableTableTableManager
    extends
        RootTableManager<
          _$ResourceDatabase,
          $LanguageTableTable,
          LanguageRow,
          $$LanguageTableTableFilterComposer,
          $$LanguageTableTableOrderingComposer,
          $$LanguageTableTableAnnotationComposer,
          $$LanguageTableTableCreateCompanionBuilder,
          $$LanguageTableTableUpdateCompanionBuilder,
          (
            LanguageRow,
            BaseReferences<
              _$ResourceDatabase,
              $LanguageTableTable,
              LanguageRow
            >,
          ),
          LanguageRow,
          PrefetchHooks Function()
        > {
  $$LanguageTableTableTableManager(
    _$ResourceDatabase db,
    $LanguageTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LanguageTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LanguageTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LanguageTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> textDirection = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LanguageTableCompanion(
                code: code,
                name: name,
                textDirection: textDirection,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                required String name,
                required String textDirection,
                Value<int> rowid = const Value.absent(),
              }) => LanguageTableCompanion.insert(
                code: code,
                name: name,
                textDirection: textDirection,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LanguageTableTable, LanguageRow>(table),
                  BaseReferences<
                    _$ResourceDatabase,
                    $LanguageTableTable,
                    LanguageRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LanguageTableTableProcessedTableManager =
    ProcessedTableManager<
      _$ResourceDatabase,
      $LanguageTableTable,
      LanguageRow,
      $$LanguageTableTableFilterComposer,
      $$LanguageTableTableOrderingComposer,
      $$LanguageTableTableAnnotationComposer,
      $$LanguageTableTableCreateCompanionBuilder,
      $$LanguageTableTableUpdateCompanionBuilder,
      (
        LanguageRow,
        BaseReferences<_$ResourceDatabase, $LanguageTableTable, LanguageRow>,
      ),
      LanguageRow,
      PrefetchHooks Function()
    >;

class $ResourceDatabaseManager {
  final _$ResourceDatabase _db;
  $ResourceDatabaseManager(this._db);
  $$ResourceTableTableTableManager get resourceTable =>
      $$ResourceTableTableTableManager(_db, _db.resourceTable);
  $$LanguageTableTableTableManager get languageTable =>
      $$LanguageTableTableTableManager(_db, _db.languageTable);
}
