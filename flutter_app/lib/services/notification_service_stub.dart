/// Stub file for conditional imports (Web platform)
/// Ces classes sont des stubs vides utilisés sur le web où mailer ne fonctionne pas

class SmtpServer {}

SmtpServer gmail(String username, String password) => SmtpServer();

class Message {
  dynamic from;
  List<dynamic> recipients = [];
  String? subject;
  String? text;
  String? html;
}

class Address {
  final String email;
  final String? name;
  Address(this.email, [this.name]);
}

class MailerException implements Exception {
  final String message;
  final List<Problem> problems;
  MailerException(this.message, [this.problems = const []]);
}

class Problem {
  final String code;
  final String msg;
  Problem(this.code, this.msg);
}

Future<dynamic> send(Message message, SmtpServer server) async {
  throw UnsupportedError('SMTP is not supported on web platform');
}
