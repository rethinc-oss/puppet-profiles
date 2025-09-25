define puppet_profiles::nginx::vhost::shopware5(
  String $domain                      = $title,
  Boolean $domain_www                 = true,
  Enum['base', 'www'] $domain_primary = 'www',
  Integer $priority                   = 100,
  Boolean $https                      = true,
  Integer $http_port                  = 80,
  Integer $https_port                 = 443,
  String $log_dir                     = '/var/log/nginx/',
  String $max_body_size               = '10M',
  String $user                        = $domain,
  String $user_dir                    = "/var/www/${domain}",
  Boolean $manage_user_dir            = true,
  Optional[String] $user_addon_group  = undef,
  Optional[Array[String]] $user_public_keys = undef,
  Optional[Hash[String, Hash]] $user_public_keydefs = lookup('puppet_profiles::base::ssh_public_keys', undef, undef, undef),
  String $website_dir                 = "${user_dir}/website",
  String $webroot_dir                 = $website_dir,
  Array[Hash] $cronjobs               = [],
  String $php_version                 = undef,
  Array[String] $php_modules          = [],
  Boolean $php_development            = false,
  String $php_memory_limit            = '64M',
  String $php_upload_limit            = '10M',
  Integer $php_execution_limit        = 30,
  String $php_location_match          = '~ \.php$',
  Hash $php_env_vars                  = {},
){
  if !defined(Class['puppet_profiles::nginx']) {
    fail('You must include the nginx profile before declaring a vhost.')
  }
  if !defined(Class['puppet_profiles::phpfpm']) {
    fail('You must include the phpfpm profile before declaring a php vhsot.')
  }
  unless $php_version =~ /(\d\.\d)/ {
    fail { "Mailformed php version: ${php_version}": }
  }

  $_vhost_name_main = "${priority}-${domain}"
  $_php_modules = union($php_modules, ['curl', 'gd', 'mbstring', 'mysql', 'xml', 'zip'])

  #############################################################################
  ### Create a base vhost & amend it with the shopware specific config
  #############################################################################

  puppet_profiles::nginx::vhost::phpfpm { $title:
    domain              => $domain,
    domain_www          => $domain_www,
    domain_primary      => $domain_primary,
    priority            => $priority,
    https               => $https,
    http_port           => $http_port,
    https_port          => $https_port,
    log_dir             => $log_dir,
    max_body_size       => $php_upload_limit,
    user                => $user,
    user_dir            => $user_dir,
    manage_user_dir     => $manage_user_dir,
    user_addon_group    => $user_addon_group,
    user_public_keys    => $user_public_keys,
    user_public_keydefs => $user_public_keydefs,
    website_dir         => $website_dir,
    webroot_dir         => $webroot_dir,
    cronjobs            => $cronjobs,
    php_version         => $php_version,
    php_modules         => $_php_modules,
    php_development     => $php_development,
    php_memory_limit    => $php_memory_limit,
    php_upload_limit    => $php_upload_limit,
    php_execution_limit => $php_execution_limit,
    php_location_match  => $php_location_match,
    php_env_vars        => $php_env_vars,
  }

  ## Deny all attems to access possible configuration files
  nginx::resource::location { "${_vhost_name_main}-deny-configfiles":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 520,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '~ \.(tpl|yml|ini|log)$',
    index_files         => [],
    location_cfg_append => {
      return     => '404',
      error_page => '404 /404_error.html',
    },
  }

  ## Deny access to media upload folder
  nginx::resource::location { "${_vhost_name_main}-deny-upload":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 521,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '^~ /media/temp/',
    index_files         => [],
    location_cfg_append => {
      return     => '404',
      error_page => '404 /404_error.html',
    },
  }

  ## Deny access to caches and log files
  nginx::resource::location { "${_vhost_name_main}-deny-caches-logs":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 522,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '^~ /var/',
    index_files         => [],
    location_cfg_append => {
      return     => '404',
      error_page => '404 /404_error.html',
    },
  }

  ## Deny access to root files
  nginx::resource::location { "${_vhost_name_main}-deny-root":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 523,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '(autoload\.php|composer\.(json|lock|phar)|CONTRIBUTING\.md|eula.*\.txt|license\.txt|README\.md|UPGRADE-(.*)\.md|.*\.dist)$',
    index_files         => [],
    location_cfg_append => {
      return     => '404',
      error_page => '404 /404_error.html',
    },
  }

  ## Deny access to shop configuration
  nginx::resource::location { "${_vhost_name_main}-deny-shop-config":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 524,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '/(web\/cache\/(config_\d+\.json|all.less))$',
    index_files         => [],
    location_cfg_append => {
      return     => '404',
      error_page => '404 /404_error.html',
    },
  }

  ## Deny access to theme configuration
  nginx::resource::location { "${_vhost_name_main}-deny-theme-config":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 525,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '/themes/(.*)(.*\.lock|package\.json|Gruntfile\.js|all\.less)$',
    index_files         => [],
    location_cfg_append => {
      return     => '404',
      error_page => '404 /404_error.html',
    },
  }

  ## Deny access to document files
  nginx::resource::location { "${_vhost_name_main}-deny-documents":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 526,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '^~ /files/documents/',
    index_files         => [],
    location_cfg_append => {
      return     => '404',
      error_page => '404 /404_error.html',
    },
  }

  ## Deny access to backups
  nginx::resource::location { "${_vhost_name_main}-deny-backups":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 527,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '^~ /files/backup/',
    index_files         => [],
    location_cfg_append => {
      return     => '404',
      error_page => '404 /404_error.html',
    },
  }

  # Restrict access to plugin xmls
  # rewrite, because this is the default behaviour for non-existing files and
  # makes it difficult to detect whether a plugin is installed or not by checking the files
  nginx::resource::location { "${_vhost_name_main}-restrict-plugin-xmls":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 528,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '~ /custom/.*(config|menu|services|plugin)\.xml$',
    index_files         => [],
    location_cfg_append => {
      rewrite => '. /shopware.php?controller=Error&action=pageNotFoundError last'
    },
  }

  # Block direct access to ESDs, but allow the follwing download options:
  #  * 'PHP' (slow)
  #  * 'X-Accel' (optimized)
  # Also see http://wiki.shopware.com/ESD_detail_1116.html#Ab_Shopware_4.2.2
  # With Shopware 5.5 a esdKey will be generated in the installation process, please consider changing this value
  nginx::resource::location { "${_vhost_name_main}-deny-esds":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 529,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '^~ /files/552211cce724117c3178e3d22bec532ec/',
    index_files         => [],
    location_cfg_append => {
      internal => ''
    },
  }

  nginx::resource::location { "${_vhost_name_main}-try-files-install":
    ensure      => present,
    server      => $_vhost_name_main,
    priority    => 530,
    ssl         => $https,
    ssl_only    => $https,
    location    => '/recovery/install',
    index_files => ['index.php'],
    try_files   => ['$uri', '/recovery/install/index.php$is_args$args'],
  }

  nginx::resource::location { "${_vhost_name_main}-try-files-update":
    ensure      => present,
    server      => $_vhost_name_main,
    priority    => 531,
    ssl         => $https,
    ssl_only    => $https,
    location    => '/recovery/update',
    index_files => [],
    raw_prepend =>
      'location /recovery/update/assets {
      }
      if (!-e $request_filename){
          rewrite . /recovery/update/index.php last;
      }',
  }

  nginx::resource::location { "${_vhost_name_main}-root":
    ensure      => present,
    server      => $_vhost_name_main,
    priority    => 532,
    ssl         => $https,
    ssl_only    => $https,
    location    => '/',
    index_files => [],
    raw_prepend =>
      'location ~* "^/themes/Frontend/(?:.+)/frontend/_public/(?:.+)\.(?:ttf|eot|svg|woff|woff2)$" {
        expires max;
        add_header Cache-Control "public";
        access_log off;
        log_not_found off;
    }

    location ~* "^/web/cache/(?:[0-9]{10})_(?:.+)\.(?:js|css)$" {
        expires max;
        add_header Cache-Control "public";
        access_log off;
        log_not_found off;
    }


    ## All static files will be served directly.
    location ~* ^.+\.(?:css|cur|js|jpe?g|gif|ico|png|svg|webp|html)$ {
        ## Defining rewrite rules
        rewrite files/documents/.* /engine last;
        rewrite backend/media/(.*) /media/$1 last;

        expires 1w;
        add_header Cache-Control "public, must-revalidate, proxy-revalidate";

        access_log off;
        # The directive enables or disables messages in error_log about files not found on disk.
        log_not_found off;

        tcp_nodelay off;
        ## Set the OS file cache.
        open_file_cache max=3000 inactive=120s;
        open_file_cache_valid 45s;
        open_file_cache_min_uses 2;
        open_file_cache_errors off;

        ## Fallback to shopware
        ## comment in if needed
        try_files $uri /shopware.php?controller=Media&action=fallback;
    }

    index shopware.php index.php;
    try_files $uri $uri/ /shopware.php$is_args$args;',
  }

  ## XML Sitemap support.
  nginx::resource::location { "${_vhost_name_main}-xml-sitemap":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 533,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '/sitemap.xml',
    index_files         => [],
    try_files           => ['$uri', '@shopware'],
    location_cfg_append => {
      log_not_found => 'off',
      access_log    => 'off',
    },
  }

  ## XML SitemapMobile support.
  nginx::resource::location { "${_vhost_name_main}-xml-sitemap-mobile":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 534,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '/sitemapMobile.xml',
    index_files         => [],
    try_files           => ['$uri', '@shopware'],
    location_cfg_append => {
      log_not_found => 'off',
      access_log    => 'off',
    },
  }

  Nginx::Resource::Location<|title == "${_vhost_name_main}-robots"|> {
    try_files => ['$uri', '@shopware'],
  }

  # Don't polute logs with messages about /favicon.ico
  nginx::resource::location { "${_vhost_name_main}-shopware":
    ensure              => present,
    server              => $_vhost_name_main,
    priority            => 535,
    ssl                 => $https,
    ssl_only            => $https,
    location            => '@shopware',
    index_files         => [],
    location_cfg_append => {
      rewrite => '/ /shopware.php'
    },
  }
}
