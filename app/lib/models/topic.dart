class TopicSummary {
  const TopicSummary({
    required this.id,
    required this.title,
    required this.category,
    required this.summary,
  });

  final String id;
  final String title;
  final String category;
  final String summary;

  factory TopicSummary.fromJson(Map<String, dynamic> json) => TopicSummary(
    id: json['id'] as String,
    title: json['title'] as String,
    category: json['category'] as String,
    summary: json['summary'] as String,
  );
}

class TopicRule {
  const TopicRule({
    required this.form,
    required this.usage,
    required this.examples,
  });

  final String form;
  final String usage;
  final List<String> examples;

  factory TopicRule.fromJson(Map<String, dynamic> json) => TopicRule(
    form: json['form'] as String,
    usage: json['usage'] as String,
    examples: (json['examples'] as List).cast<String>(),
  );
}

class Topic extends TopicSummary {
  const Topic({
    required super.id,
    required super.title,
    required super.category,
    required super.summary,
    required this.explanation,
    required this.rules,
    required this.tip,
  });

  final String explanation;
  final List<TopicRule> rules;
  final String tip;

  factory Topic.fromJson(Map<String, dynamic> json) => Topic(
    id: json['id'] as String,
    title: json['title'] as String,
    category: json['category'] as String,
    summary: json['summary'] as String,
    explanation: json['explanation'] as String,
    rules: (json['rules'] as List)
        .map((rule) => TopicRule.fromJson(rule as Map<String, dynamic>))
        .toList(),
    tip: json['tip'] as String,
  );
}
