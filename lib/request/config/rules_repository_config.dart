class RulesRepositoryConfig {
  const RulesRepositoryConfig._();

  static String normalizeForStorage(String input) {
    if (input.trim().isEmpty) {
      return '';
    }
    final normalized = _baseUri(input).toString();
    return normalized;
  }

  static Uri catalogUri(String repository) {
    return _baseUri(repository).resolve('index.json');
  }

  static Uri ruleUri(String repository, String ruleName) {
    return _baseUri(
      repository,
    ).resolveUri(Uri(pathSegments: ['$ruleName.json']));
  }

  static Uri _baseUri(String repository) {
    final value = repository.trim();
    if (value.isEmpty) {
      throw const FormatException('Add a repository link first');
    }

    final uri = Uri.tryParse(value);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        !uri.hasAuthority ||
        uri.host.isEmpty) {
      throw const FormatException('Repository links must be valid HTTP or HTTPS addresses');
    }
    if (uri.userInfo.isNotEmpty) {
      throw const FormatException('Repository links can\'t include a username or password');
    }
    if (uri.hasQuery || uri.hasFragment) {
      throw const FormatException('Repository links can\'t include a query or fragment');
    }
    if (uri.host == 'github.com') {
      throw const FormatException('Use the raw file address, not the GitHub page');
    }

    // Keep inner empty segments, e.g. in proxy prefixes like `/https://...`.
    final segments = [...uri.pathSegments];
    while (segments.isNotEmpty && segments.last.isEmpty) {
      segments.removeLast();
    }
    final last = segments.isEmpty ? null : segments.last;
    if (last?.toLowerCase() == 'index.json') {
      segments.removeLast();
    } else if (last != null && last.contains('.') && !uri.path.endsWith('/')) {
      throw const FormatException('The link must be a folder or end in index.json');
    }

    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      pathSegments: [...segments, ''],
    );
  }
}
