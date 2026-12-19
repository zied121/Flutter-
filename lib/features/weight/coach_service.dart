import 'package:main_app/core/app_config.dart';
import 'package:main_app/core/gemini_json.dart';
import 'package:main_app/core/openai_client.dart';

import 'rag_knowledge_base.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final List<String>? retrievedSources; // Fiches RAG extraites

  ChatMessage({
    required this.text,
    required this.isUser,
    DateTime? timestamp,
    this.retrievedSources,
  }) : timestamp = timestamp ?? DateTime.now();
}

class CoachFacts {
  final double? weightKg;
  final String? goalLabel;
  final double? targetKg;
  final String? planLabel;
  final int? kcalTarget;
  final double? proteinTargetG;
  final int kcalToday;
  final double proteinTodayG;
  final int mealCount;
  final int activityMinutes;
  final String? profileName;
  final String? forecastLine;

  const CoachFacts({
    this.weightKg,
    this.goalLabel,
    this.targetKg,
    this.planLabel,
    this.kcalTarget,
    this.proteinTargetG,
    this.kcalToday = 0,
    this.proteinTodayG = 0,
    this.mealCount = 0,
    this.activityMinutes = 0,
    this.profileName,
    this.forecastLine,
  });

  int? get kcalLeft => kcalTarget == null ? null : kcalTarget! - kcalToday;

  double? get proteinLeft =>
      proteinTargetG == null ? null : proteinTargetG! - proteinTodayG;
}

String coachGreeting(CoachFacts facts) {
  final hour = DateTime.now().hour;
  final hello = hour < 18 ? 'Bonjour' : 'Bonsoir';
  final lines = <String>['$hello. Voici où vous en êtes.'];
  if (facts.weightKg != null) {
    final goal = facts.targetKg == null
        ? ''
        : ', objectif ${facts.targetKg!.toStringAsFixed(1)} kg';
    lines.add('Poids : **${facts.weightKg!.toStringAsFixed(1)} kg**$goal.');
  } else {
    lines.add('Aucune pesée pour l\'instant. Ajoutez-en une dans Suivi.');
  }
  if (facts.kcalTarget != null) {
    final left = facts.kcalLeft!;
    final kcalLine = left >= 0
        ? 'Il reste **$left kcal** sur ${facts.kcalTarget}.'
        : 'La cible du jour est dépassée de **${-left} kcal**.';
    lines.add(kcalLine);
  }
  if (facts.proteinTargetG != null) {
    lines.add(
      'Protéines : **${facts.proteinTodayG.round()} g** sur ${facts.proteinTargetG!.round()} g.',
    );
  }
  if (facts.profileName != null) {
    lines.add('Profil : **${facts.profileName}**.');
  }
  if (facts.forecastLine != null) {
    lines.add(facts.forecastLine!);
  }
  if (facts.mealCount == 0) {
    lines.add('Le journal du jour est encore vide.');
  }
  lines.add(
    'Demandez un repas pour ce soir, un plan de 7 jours, ou quoi faire après un écart.',
  );
  return lines.join('\n\n');
}

class CoachService {
  static const _system = '''
Tu es le coach NutriLens. Tu parles français, simplement, comme un coach qui connaît déjà le dossier de la personne.

Comment répondre :
1. Réponds d'abord à la question, en une ou deux phrases.
2. Utilise les chiffres du contexte réel. N'invente jamais un poids, des calories ou une pesée qui n'y figurent pas. S'il manque une donnée, dis-le.
3. Les fiches de référence sont un rappel, pas un texte à recopier.
4. Termine par deux ou trois actions concrètes pour aujourd'hui, en puces.
5. Reste bref. Mets les titres importants en **gras**.
6. Pas de diagnostic. En cas de douleur, de malaise ou de question médicale, oriente vers un professionnel de santé.
7. Si la question n'a rien à voir avec l'alimentation, le poids ou l'activité, ramène poliment la conversation à ce suivi.
''';

  bool get hasCredentials => AppConfig.hasOpenAiKey;

  Future<String> greet(CoachFacts facts) async {
    final json = await GeminiJson.object('''
Rédige l'accueil du coach NutriLens en français.

Contexte réel :
- Poids : ${facts.weightKg ?? 'aucune pesée'}
- Objectif : ${facts.goalLabel ?? 'non défini'} ${facts.targetKg ?? ''}
- Calories du jour : ${facts.kcalToday} notées, cible ${facts.kcalTarget ?? 'inconnue'}, reste ${facts.kcalLeft ?? 'inconnu'}
- Protéines : ${facts.proteinTodayG} g sur ${facts.proteinTargetG ?? 'inconnu'}
- Repas notés aujourd'hui : ${facts.mealCount}
- Activité aujourd'hui : ${facts.activityMinutes} min
- Profil : ${facts.profileName ?? 'pas encore analysé'}
- Prévision : ${facts.forecastLine ?? 'aucune'}

Utilise uniquement ces chiffres. 4 à 7 phrases. Termine en invitant à poser une question.
Réponds avec ce JSON : {"text":"..."}
''');
    final text = GeminiJson.text(json['text']);
    if (text.isEmpty) throw Exception('Accueil OpenAI vide');
    return text;
  }

  /// Pipeline RAG avec contrôle strict de la température pour éviter la moindre hallucination.
  Future<({String responseText, List<String> sources})> chat({
    required String contextSummary,
    required CoachFacts facts,
    required List<ChatMessage> history,
    required String userMessage,
  }) async {
    final retrievedDocs = RagKnowledgeBase.search(userMessage, topK: 1);
    final sources = retrievedDocs.map((d) => d.title).toList();

    if (!hasCredentials) {
      return (
        responseText:
            'Le coach OpenAI est indisponible : la clé API est absente.',
        sources: sources,
      );
    }

    try {
      final messages = <Map<String, dynamic>>[
        {'role': 'system', 'content': _system},
        {
          'role': 'user',
          'content':
              'Initialisation du fil de discussion avec le coach NutriLens.',
        },
        {
          'role': 'assistant',
          'content':
              'Bonjour ! Je suis votre coach NutriLens. Je suis prêt à analyser vos données et à répondre à vos questions.',
        },
      ];

      for (final msg in history) {
        messages.add({
          'role': msg.isUser ? 'user' : 'assistant',
          'content': msg.text,
        });
      }

      final userPromptWithRag = StringBuffer()
        ..writeln('=== CONTEXTE REEL DE L\'UTILISATEUR ===')
        ..writeln(contextSummary);

      if (retrievedDocs.isNotEmpty) {
        userPromptWithRag.writeln(
          '\n=== FICHES DE REFERENCE DE LA BASE RAG NUTRILENS ===',
        );
        for (final doc in retrievedDocs) {
          userPromptWithRag.writeln('• [${doc.title}] : ${doc.content}');
        }
      }

      userPromptWithRag.writeln('\n=== QUESTION DE L\'UTILISATEUR ===');
      userPromptWithRag.writeln(userMessage);
      userPromptWithRag.writeln(
        '\nRépondez à la question. Citez les chiffres du contexte quand ils servent la réponse. Ne recopiez pas les fiches.',
      );

      messages.add({'role': 'user', 'content': userPromptWithRag.toString()});

      final text = await OpenAiClient.complete(
        messages: messages,
        temperature: 0.4,
        topP: 0.9,
        maxTokens: 700,
        timeout: const Duration(seconds: 40),
      );

      return (responseText: text, sources: sources);
    } catch (_) {
      return (
        responseText: 'OpenAI n\'a pas pu répondre pour le moment. Réessayez.',
        sources: sources,
      );
    }
  }
}
