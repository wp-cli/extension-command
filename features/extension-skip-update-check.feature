Feature: Skip remote update checks when listing extensions without update fields

  Scenario: Plugin and theme list skip update API calls unless update fields or filters are requested
    Given a WP install
    And a wp-content/mu-plugins/track-update-http.php file:
      """
      <?php
      add_filter(
          'pre_http_request',
          static function ( $pre, $args, $url ) {
              if ( false !== strpos( $url, 'api.wordpress.org' ) ) {
                  WP_CLI::warning( 'UPDATE_HTTP_CALLED: ' . $url );
                  return [
                      'headers'  => [],
                      'body'     => json_encode( [ 'plugins' => [], 'themes' => [], 'translations' => [], 'no_update' => [] ] ),
                      'response' => [ 'code' => 200, 'message' => 'OK' ],
                      'cookies'  => [],
                      'filename' => null,
                  ];
              }
              return $pre;
          },
          10,
          3
      );
      """

    # Listing only non-update fields must not trigger remote api.wordpress.org update checks
    When I run `wp plugin list --field=name`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    When I run `wp plugin list --fields=name,status,version --format=json`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    When I run `wp theme list --field=name`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    # Requesting an update-dependent field still performs the update check
    When I try `wp plugin list --fields=name,update`
    Then the return code should be 0
    And STDERR should contain:
      """
      UPDATE_HTTP_CALLED
      """

    # Filtering by update status still performs the update check
    When I try `wp plugin list --field=name --update=available`
    Then the return code should be 0
    And STDERR should contain:
      """
      UPDATE_HTTP_CALLED
      """
