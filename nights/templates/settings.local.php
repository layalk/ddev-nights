<?php
// #ddev-generated

/**
 * @file
 */

$settings['config_sync_directory'] = '../config/sync';

$settings['file_private_path'] = '../private';

/**
 * Enable local development services.
 */
$settings['container_yamls'][] = $app_root . '/' . $site_path . '/development.services.yml';

/**
 * Show all error messages, with backtrace information.
 *
 * In case the error level could not be fetched from the database, as for
 * example the database connection failed, we rely only on this value.
 */
$config['system.logging']['error_level'] = 'verbose';

/**
 * Disable CSS and JS aggregation.
 */
$config['system.performance']['css']['preprocess'] = FALSE;
$config['system.performance']['js']['preprocess'] = FALSE;

/**
 * Disable the render cache.
 *
 * Note: you should test with the render cache enabled, to ensure the correct
 * cacheability metadata is present. However, in the early stages of
 * development, you may want to disable it.
 *
 * This setting disables the render cache by using the Null cache back-end
 * defined by the development.services.yml file above.
 *
 * Only use this setting once the site has been installed.
 */
$settings['cache']['bins']['render'] = 'cache.backend.null';

/**
 * Disable caching for migrations.
 *
 * Uncomment the code below to only store migrations in memory and not in the
 * database. This makes it easier to develop custom migrations.
 */
$settings['cache']['bins']['discovery_migration'] = 'cache.backend.memory';

/**
 * Disable Internal Page Cache.
 *
 * Note: you should test with Internal Page Cache enabled, to ensure the correct
 * cacheability metadata is present. However, in the early stages of
 * development, you may want to disable it.
 *
 * This setting disables the page cache by using the Null cache back-end
 * defined by the development.services.yml file above.
 *
 * Only use this setting once the site has been installed.
 */
$settings['cache']['bins']['page'] = 'cache.backend.null';

/**
 * Disable Dynamic Page Cache.
 *
 * Note: you should test with Dynamic Page Cache enabled, to ensure the correct
 * cacheability metadata is present (and hence the expected behavior). However,
 * in the early stages of development, you may want to disable it.
 */
$settings['cache']['bins']['dynamic_page_cache'] = 'cache.backend.null';

/**
 * Allow test modules and themes to be installed.
 *
 * Drupal ignores test modules and themes by default for performance reasons.
 * During development it can be useful to install test extensions for debugging
 * purposes.
 */
$settings['extension_discovery_scan_tests'] = TRUE;

/**
 * Enable access to rebuild.php.
 *
 * This setting can be enabled to allow Drupal's php and database cached
 * storage to be cleared via the rebuild.php page. Access to this page can also
 * be gained by generating a query string from rebuild_token_calculator.sh and
 * using these parameters in a request to rebuild.php.
 */
$settings['rebuild_access'] = TRUE;

/**
 * Skip file system permissions hardening.
 *
 * The system module will periodically check the permissions of your site's
 * site directory to ensure that it is not writable by the website user. For
 * sites that are managed with a version control system, this can cause problems
 * when files in that directory such as settings.php are updated, because the
 * user pulling in the changes won't have permissions to modify files in the
 * directory.
 */
$settings['skip_permissions_hardening'] = TRUE;

// Stage File Proxy settings.
$config['stage_file_proxy.settings']['origin'] = getenv('STAGE_FILE_PROXY_URL');

$config['simple_sitemap_engines.settings']['enabled'] = FALSE;
$config['simple_sitemap_engines.settings']['index_now_enabled'] = FALSE;

$config['update.settings']['notification']['emails'] = '';

$config['media.settings']['iframe_domain'] = '';

$config['google_analytics.settings']['account'] = '';

// Disable every Google Tag container. The module loads any enabled container
// and ignores default_google_tag_entity. IDs differ per site, so they are read
// from the exported config.
foreach (glob($app_root . '/' . $settings['config_sync_directory'] . '/google_tag.container.*.yml') ?: [] as $google_tag_file) {
  $config[basename($google_tag_file, '.yml')]['status'] = FALSE;
}
unset($google_tag_file);

$config['symfony_mailer_lite.settings']['default_transport'] = 'native';

// Disable Shield.
$config['shield.settings']['shield_enable'] = FALSE;

// Disable TFA locally.
$config['tfa.settings']['enabled'] = FALSE;

// Disable any IP restrictions.
$config['restrict_ip.settings']['enable'] = FALSE;

// Exclude dev modules from config sync.
$settings['config_exclude_modules'] = ['devel', 'stage_file_proxy', 'twig_vardumper', 'config_override_warn', 'search_api_solr_admin', 'auto_increment_alter'];

/**
 * If there is a local projects settings file, then include it.
 */
$local_project_settings = __DIR__ . "/settings.local.project.php";
if (file_exists($local_project_settings)) {
  include $local_project_settings;
}
