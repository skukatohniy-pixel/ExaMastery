import 'dart:convert';
import 'package:flutter/services.dart';

class TheoryBlock {
  final String title;
  final String body;
  final String type; // 'theory', 'example', 'lifehack'

  const TheoryBlock({
    required this.title,
    required this.body,
    required this.type,
  });

  factory TheoryBlock.fromJson(Map<String, dynamic> json) {
    return TheoryBlock(
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? 'theory',
    );
  }
}

class ProblemItem {
  final String id;
  final String num;
  final String diff; // 'easy', 'medium', 'hard', 'ct'
  final String topic;
  final String text;
  final List<String> options;
  final String answer;
  final String solution;

  const ProblemItem({
    required this.id,
    required this.num,
    required this.diff,
    required this.topic,
    required this.text,
    required this.options,
    required this.answer,
    required this.solution,
  });

  factory ProblemItem.fromJson(Map<String, dynamic> json) {
    final rawOpts = json['options'];
    final opts = rawOpts is List
        ? rawOpts.map((e) => e.toString()).toList()
        : <String>[];
    return ProblemItem(
      id: json['id']?.toString() ?? '',
      num: json['num']?.toString() ?? '',
      diff: json['diff']?.toString() ?? 'medium',
      topic: json['topic']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      options: opts,
      answer: json['answer']?.toString() ?? '',
      solution: json['solution']?.toString() ?? '',
    );
  }
}

class MiniTestItem {
  final String id;
  final String num;
  final String part;
  final String text;
  final List<String> options;
  final String answer;
  final String solution;

  const MiniTestItem({
    required this.id,
    required this.num,
    required this.part,
    required this.text,
    required this.options,
    required this.answer,
    required this.solution,
  });

  factory MiniTestItem.fromJson(Map<String, dynamic> json) {
    final rawOpts = json['options'];
    final opts = rawOpts is List
        ? rawOpts.map((e) => e.toString()).toList()
        : <String>[];
    return MiniTestItem(
      id: json['id']?.toString() ?? '',
      num: json['num']?.toString() ?? '',
      part: json['part']?.toString() ?? 'B',
      text: json['text']?.toString() ?? '',
      options: opts,
      answer: json['answer']?.toString() ?? '',
      solution: json['solution']?.toString() ?? '',
    );
  }
}

class SubjectFolder {
  final String id;
  final String title;
  final List<TheoryBlock> theory;
  final List<ProblemItem> problems;

  const SubjectFolder({
    required this.id,
    required this.title,
    required this.theory,
    required this.problems,
  });

  factory SubjectFolder.fromJson(Map<String, dynamic> json) {
    return SubjectFolder(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      theory: (json['theory'] as List? ?? [])
          .map((e) => TheoryBlock.fromJson(e as Map<String, dynamic>))
          .toList(),
      problems: (json['problems'] as List? ?? [])
          .map((e) => ProblemItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SubjectSection {
  final String id;
  final String title;
  final List<SubjectFolder> folders;
  final List<MiniTestItem> minitest;

  const SubjectSection({
    required this.id,
    required this.title,
    required this.folders,
    required this.minitest,
  });

  List<ProblemItem> get allProblems =>
      folders.expand((f) => f.problems).toList();

  factory SubjectSection.fromJson(Map<String, dynamic> json) {
    return SubjectSection(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      folders: (json['folders'] as List? ?? [])
          .map((e) => SubjectFolder.fromJson(e as Map<String, dynamic>))
          .toList(),
      minitest: (json['minitest'] as List? ?? [])
          .map((e) => MiniTestItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SubjectData {
  final String subjectId;
  final String title;
  final String subtitle;
  final int totalProblems;
  final List<SubjectSection> sections;

  const SubjectData({
    required this.subjectId,
    required this.title,
    required this.subtitle,
    required this.totalProblems,
    required this.sections,
  });

  List<ProblemItem> get allProblems =>
      sections.expand((s) => s.allProblems).toList();

  factory SubjectData.fromJson(Map<String, dynamic> json) {
    return SubjectData(
      subjectId: json['subjectId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      totalProblems: (json['totalProblems'] as num?)?.toInt() ?? 0,
      sections: (json['sections'] as List? ?? [])
          .map((e) => SubjectSection.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  static Future<SubjectData> loadAsset(String assetPath) async {
    final raw = await rootBundle.loadString(assetPath);
    return SubjectData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}
