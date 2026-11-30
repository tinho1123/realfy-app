/// Versão do app, definida pelo CI com --dart-define (veja .github/workflows/android.yml).
const appVersao = String.fromEnvironment('APP_VERSAO', defaultValue: 'dev');
const appBuild = String.fromEnvironment('APP_BUILD', defaultValue: '0');
const appVersaoTexto = 'Versão $appVersao (build $appBuild)';
