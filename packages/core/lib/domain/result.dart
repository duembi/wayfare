/// Katman sınırları arasında hata taşımak için kullanılan tip — exception
/// katmanlar arası uçmaz (CLAUDE.md §5 "Result / Either" deseni).
sealed class Result<T, F> {
  const Result();

  /// Başarılıysa `true`.
  bool get isOk => this is Ok<T, F>;

  /// Başarısızsa `true`.
  bool get isErr => this is Err<T, F>;

  /// Başarılıysa değeri, değilse `null` döner.
  T? get valueOrNull => switch (this) {
    Ok<T, F>(:final value) => value,
    Err<T, F>() => null,
  };

  /// Başarısızsa hatayı, değilse `null` döner.
  F? get failureOrNull => switch (this) {
    Ok<T, F>() => null,
    Err<T, F>(:final failure) => failure,
  };

  /// Her iki dalı da tek bir değere indirger — `switch` yazmadan kısa yol.
  R when<R>({
    required R Function(T value) ok,
    required R Function(F failure) err,
  }) {
    return switch (this) {
      Ok<T, F>(:final value) => ok(value),
      Err<T, F>(:final failure) => err(failure),
    };
  }
}

/// Başarılı sonuç.
final class Ok<T, F> extends Result<T, F> {
  /// [value] ile başarılı bir sonuç oluşturur.
  const Ok(this.value);

  /// Başarılı değer.
  final T value;
}

/// Başarısız sonuç.
final class Err<T, F> extends Result<T, F> {
  /// [failure] ile başarısız bir sonuç oluşturur.
  const Err(this.failure);

  /// Hata değeri.
  final F failure;
}
