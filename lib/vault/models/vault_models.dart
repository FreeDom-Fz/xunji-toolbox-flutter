import 'package:flutter/foundation.dart';

/// 一条解密后的密码记录。标题与标签在盘上是明文，用于列表与搜索；
/// 用户名、密码、备注都在密文里。
@immutable
class VaultEntry {
  const VaultEntry({
    required this.id,
    required this.title,
    required this.username,
    required this.password,
    required this.notes,
    required this.tags,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String username;
  final String password;
  final String notes;
  final List<String> tags;
  final DateTime updatedAt;

  VaultEntry copyWith({
    String? title,
    String? username,
    String? password,
    String? notes,
    List<String>? tags,
    DateTime? updatedAt,
  }) {
    return VaultEntry(
      id: id,
      title: title ?? this.title,
      username: username ?? this.username,
      password: password ?? this.password,
      notes: notes ?? this.notes,
      tags: tags ?? this.tags,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// 盘上的一条：标题、标签、时间保留明文，三样敏感字段合成一段 GCM 密文。
@immutable
class VaultRecord {
  const VaultRecord({
    required this.id,
    required this.title,
    required this.tags,
    required this.updatedAt,
    required this.payload,
  });

  final String id;
  final String title;
  final List<String> tags;
  final DateTime updatedAt;
  final String payload;
}
