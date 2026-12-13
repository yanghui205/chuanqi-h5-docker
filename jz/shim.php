<?php
/**
 * PHP 5.x -> PHP 8.x 兼容层：让老站点的 mysql_* 函数在 PHP 8.1 + MariaDB 下可用
 * 通过 php.ini 的 auto_prepend_file 全局加载，无需改动站点源码
 * 默认端口跟随 mysqli.default_port，方便多套共存时错开数据库端口
 */
if (!function_exists('mysql_connect')) {
    $GLOBALS['__mysql_link'] = null;

    function mysql_connect($host = '127.0.0.1', $user = 'root', $pass = '', $new_link = false, $port = 0)
    {
        if (!$port) $port = (int)ini_get('mysqli.default_port');
        $c = @mysqli_connect($host, $user, $pass, '', (int)$port);
        if (!$c) return false;
        $GLOBALS['__mysql_link'] = $c;
        return $c;
    }
    function mysql_pconnect($host = '127.0.0.1', $user = 'root', $pass = '', $port = 3306)
    { return mysql_connect($host, $user, $pass, false, $port); }
    function mysql_select_db($db, $link = null)
    { $link = $link ?: $GLOBALS['__mysql_link']; return mysqli_select_db($link, $db); }
    function mysql_query($sql, $link = null)
    { $link = $link ?: $GLOBALS['__mysql_link']; return mysqli_query($link, $sql); }
    function mysql_fetch_array($r, $t = MYSQLI_BOTH)
    { return ($r instanceof mysqli_result) ? mysqli_fetch_array($r, $t) : false; }
    function mysql_fetch_assoc($r)
    { return ($r instanceof mysqli_result) ? mysqli_fetch_assoc($r) : false; }
    function mysql_fetch_row($r)
    { return ($r instanceof mysqli_result) ? mysqli_fetch_row($r) : false; }
    function mysql_num_rows($r)
    { return ($r instanceof mysqli_result) ? mysqli_num_rows($r) : 0; }
    function mysql_affected_rows($link = null)
    { $link = $link ?: $GLOBALS['__mysql_link']; return mysqli_affected_rows($link); }
    function mysql_insert_id($link = null)
    { $link = $link ?: $GLOBALS['__mysql_link']; return mysqli_insert_id($link); }
    function mysql_error($link = null)
    { $link = $link ?: $GLOBALS['__mysql_link']; return $link ? mysqli_error($link) : mysqli_connect_error(); }
    function mysql_errno($link = null)
    { $link = $link ?: $GLOBALS['__mysql_link']; return $link ? mysqli_errno($link) : 0; }
    function mysql_real_escape_string($s, $link = null)
    { $link = $link ?: $GLOBALS['__mysql_link']; return $link ? mysqli_real_escape_string($link, $s) : addslashes($s); }
    function mysql_escape_string($s) { return addslashes($s); }
    function mysql_close($link = null)
    { $link = $link ?: $GLOBALS['__mysql_link']; return $link ? mysqli_close($link) : true; }
    function mysql_version()
    { $l = $GLOBALS['__mysql_link']; return $l ? mysqli_get_server_info($l) : '10.6'; }
    function mysql_get_server_info($link = null) { return mysql_version(); }
    function mysql_client_encoding($link = null) { return 'utf8'; }
    function mysql_set_charset($cs, $link = null)
    { $link = $link ?: $GLOBALS['__mysql_link']; return $link ? mysqli_set_charset($link, $cs) : false; }
    function mysql_free_result($r)
    { if ($r instanceof mysqli_result) mysqli_free_result($r); return true; }
}
