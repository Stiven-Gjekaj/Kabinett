import 'text.dart';

/// The limits of an expression. A type file comes from a stranger.
const maxExpressionLength = 500;
const _maxDepth = 24;
const _maxTextResult = 2000;

/// A fault in an expression, in words for the author of the type.
class ExpressionException implements Exception {
  const ExpressionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A parsed expression of a calculated field.
///
/// The language has numbers, text in double quotes, field keys, arithmetic,
/// comparison, `&` to join text, and the functions `if`, `round`, and `year`.
/// It has no loops and no access to other data.
class Expression {
  Expression._(this._root, this.fields);

  factory Expression.parse(String source) {
    if (source.length > maxExpressionLength) {
      throw const ExpressionException(
        'The formula is longer than $maxExpressionLength characters',
      );
    }
    final parser = _Parser(_tokenize(source));
    final root = parser.parse();
    return Expression._(root, parser.fields);
  }

  final _Node _root;

  /// The keys of the fields that the expression reads.
  final Set<String> fields;

  /// Calculates the result. A missing value gives null.
  Object? evaluate(Object? Function(String key) read) {
    final result = _root.eval(read);
    if (result is double) {
      if (!result.isFinite) return null;
      if (result == result.roundToDouble() && result.abs() < 1e15) {
        return result.toInt();
      }
    }
    return result;
  }
}

enum _T { number, text, name, op, end }

class _Token {
  const _Token(this.type, this.text);
  final _T type;
  final String text;
}

final _tokenPattern = RegExp(
  r'\s*(?:(\d+(?:\.\d+)?)|"([^"]*)"|([a-z][a-z0-9_]*)|(<=|>=|==|!=|[-+*/&<>(),]))',
);

List<_Token> _tokenize(String source) {
  final tokens = <_Token>[];
  final text = source.trimRight();
  var at = 0;
  while (at < text.length) {
    final match = _tokenPattern.matchAsPrefix(text, at);
    if (match == null) {
      throw ExpressionException(
        'The formula has a sign that is not permitted at position ${at + 1}',
      );
    }
    if (match[1] != null) {
      tokens.add(_Token(_T.number, match[1]!));
    } else if (match[2] != null) {
      tokens.add(_Token(_T.text, match[2]!));
    } else if (match[3] != null) {
      tokens.add(_Token(_T.name, match[3]!));
    } else {
      tokens.add(_Token(_T.op, match[4]!));
    }
    at = match.end;
  }
  tokens.add(const _Token(_T.end, ''));
  return tokens;
}

const _precedence = {
  '==': 1, '!=': 1, '<': 2, '>': 2, '<=': 2, '>=': 2, //
  '&': 3, '+': 4, '-': 4, '*': 5, '/': 5,
};

const _functions = {'if': (3, 3), 'round': (1, 2), 'year': (1, 1)};

class _Parser {
  _Parser(this._tokens);

  final List<_Token> _tokens;
  final fields = <String>{};
  int _at = 0;

  _Token get _token => _tokens[_at];

  _Node parse() {
    final node = _binary(0, 0);
    if (_token.type != _T.end) {
      throw ExpressionException('The formula does not expect "${_token.text}"');
    }
    return node;
  }

  _Node _binary(int minimum, int depth) {
    if (depth > _maxDepth) {
      throw const ExpressionException('The formula is too complex');
    }
    var left = _unary(depth);
    while (_token.type == _T.op) {
      final op = _token.text;
      final level = _precedence[op];
      if (level == null || level <= minimum) break;
      _at++;
      left = _Binary(op, left, _binary(level, depth + 1));
    }
    return left;
  }

  _Node _unary(int depth) {
    if (depth > _maxDepth) {
      throw const ExpressionException('The formula is too complex');
    }
    final token = _token;
    _at++;
    switch (token.type) {
      case _T.number:
        return _Literal(num.parse(token.text));
      case _T.text:
        return _Literal(token.text);
      case _T.name:
        if (_isOp('(')) return _call(token.text, depth);
        fields.add(token.text);
        return _Field(token.text);
      case _T.op when token.text == '-':
        return _Binary('-', const _Literal(0), _unary(depth + 1));
      case _T.op when token.text == '(':
        final node = _binary(0, depth + 1);
        _expect(')');
        return node;
      case _T.op:
        throw ExpressionException(
          'The formula does not expect "${token.text}"',
        );
      case _T.end:
        throw const ExpressionException('The formula is not complete');
    }
  }

  _Node _call(String name, int depth) {
    final arity = _functions[name];
    if (arity == null) {
      throw ExpressionException('The formula has no function "$name"');
    }
    _expect('(');
    final arguments = <_Node>[_binary(0, depth + 1)];
    while (_isOp(',')) {
      _at++;
      arguments.add(_binary(0, depth + 1));
    }
    _expect(')');
    if (arguments.length < arity.$1 || arguments.length > arity.$2) {
      throw ExpressionException('"$name" has the wrong number of parts');
    }
    return _Call(name, arguments);
  }

  bool _isOp(String text) => _token.type == _T.op && _token.text == text;

  void _expect(String text) {
    if (!_isOp(text)) {
      throw ExpressionException('The formula needs "$text"');
    }
    _at++;
  }
}

typedef _Read = Object? Function(String key);

sealed class _Node {
  const _Node();
  Object? eval(_Read read);
}

class _Literal extends _Node {
  const _Literal(this.value);
  final Object value;
  @override
  Object? eval(_Read read) => value;
}

class _Field extends _Node {
  const _Field(this.key);
  final String key;
  @override
  Object? eval(_Read read) => read(key);
}

class _Binary extends _Node {
  const _Binary(this.op, this.left, this.right);
  final String op;
  final _Node left;
  final _Node right;

  @override
  Object? eval(_Read read) {
    final a = left.eval(read);
    final b = right.eval(read);
    switch (op) {
      case '&':
        final text = '${displayText(a)}${displayText(b)}';
        return text.length > _maxTextResult
            ? text.substring(0, _maxTextResult)
            : text;
      case '==':
        return a == b;
      case '!=':
        return a != b;
      case '<' || '>' || '<=' || '>=':
        final order = switch ((a, b)) {
          (final num x, final num y) => x.compareTo(y),
          (final String x, final String y) => x.compareTo(y),
          _ => null,
        };
        if (order == null) return null;
        return switch (op) {
          '<' => order < 0,
          '>' => order > 0,
          '<=' => order <= 0,
          _ => order >= 0,
        };
      default:
        if (a is! num || b is! num) return null;
        return switch (op) {
          '+' => a + b,
          '-' => a - b,
          '*' => a * b,
          _ => b == 0 ? null : a / b,
        };
    }
  }
}

class _Call extends _Node {
  const _Call(this.name, this.arguments);
  final String name;
  final List<_Node> arguments;

  @override
  Object? eval(_Read read) {
    switch (name) {
      case 'if':
        return arguments[arguments[0].eval(read) == true ? 1 : 2].eval(read);
      case 'round':
        final value = arguments[0].eval(read);
        final digits = arguments.length > 1 ? arguments[1].eval(read) : 0;
        if (value is! num || digits is! num) return null;
        if (!value.isFinite || !digits.isFinite) return null;
        return num.parse(value.toStringAsFixed(digits.toInt().clamp(0, 10)));
      default:
        final value = arguments[0].eval(read);
        return value is String && value.length >= 4
            ? int.tryParse(value.substring(0, 4))
            : null;
    }
  }
}
