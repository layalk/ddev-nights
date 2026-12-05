// #ddev-generated
// Browsersync config for Nights Drupal sites, used by `ddev browsersync`.
// Adapted from ddev/ddev-browsersync (Apache-2.0).
const docroot = process.env.DDEV_DOCROOT || 'web';
const proxyTarget = process.env.DDEV_PRIMARY_URL.replace(/^https:/, 'http:');

module.exports = {
  // Watch only custom code; Twig changes reload because the Nights hooks
  // turn on twig_debug / twig_cache_disable.
  files: [
    `${docroot}/themes/custom/**/*.{css,js,twig,svg}`,
    `${docroot}/modules/custom/**/*.{css,js,twig,php,module,theme}`,
  ],
  ignore: ['**/node_modules/**', '**/vendor/**'],
  port: 3000,
  open: false,
  ui: false,
  notify: false,
  proxy: { target: proxyTarget },
  host: process.env.DDEV_HOSTNAME,
};
