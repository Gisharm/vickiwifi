<?php

/**
 * Oracle Cloud production config for PHPNuxBill.
 *
 * This file is mounted read-only into the app container. Database
 * credentials come from container environment variables, not from Git.
 */

define('APP_URL', getenv('APP_URL') ?: 'http://localhost');

$_app_stage = 'Live';

$db_host = getenv('DB_HOST') ?: 'mysql';
$db_user = getenv('DB_USER') ?: 'nuxbill';
$db_pass = getenv('DB_PASSWORD') ?: '';
$db_name = getenv('DB_NAME') ?: 'nuxbill';

if ($_app_stage != 'Live') {
    error_reporting(E_ERROR);
    ini_set('display_errors', 1);
    ini_set('display_startup_errors', 1);
} else {
    error_reporting(E_ERROR);
    ini_set('display_errors', 0);
    ini_set('display_startup_errors', 0);
}
