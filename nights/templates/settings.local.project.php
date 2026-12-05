<?php
// #ddev-generated

// phpcs:ignoreFile

/**
 * @file
  * This file is for settings that are specific to the project and environment.
  * It is included from settings.php, which should be used for settings that are common to all environments.
 */

$databases['migrate']['default'] = array (
  'database' => 'd7',
  'username' => 'db',
  'password' => 'db',
  'prefix' => '',
  'host' => 'localhost',
  'port' => '3306',
  'namespace' => 'Drupal\Core\Database\Driver\mysql',
  'driver' => 'mysql',
  'charset' => 'utf8mb4',
  'collation' => 'utf8mb4_unicode_ci',
  'init_commands' => [
    'isolation_level' => 'SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED',
  ],
);

/**
 * Disable caching for migrations.
 *
 * Uncomment the code below to only store migrations in memory and not in the
 * database. This makes it easier to develop custom migrations.
 */
// $settings['cache']['bins']['discovery_migration'] = 'cache.backend.null';
$config['search_api.index.main']['options']['index_directly'] = FALSE;
$settings['media_migration_embed_token_transform_destination_filter_plugin'] = 'media_embed';

