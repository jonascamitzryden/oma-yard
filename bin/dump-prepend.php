<?php
// Loaded only for PHP servers Yard starts. Captures dump() on this machine.
// The directory and site are fixed before project code runs.

$yardDumpDir = getenv('YARD_DUMP_DIR');
$yardDumpSite = getenv('YARD_DUMP_SITE');
$yardDumpOk = is_string($yardDumpDir)
    && is_string($yardDumpSite)
    && preg_match('#^/[A-Za-z0-9._+/-]+$#', $yardDumpDir) === 1
    && !str_contains($yardDumpDir, '..')
    && preg_match('/^[A-Za-z0-9][A-Za-z0-9._-]{0,80}$/', $yardDumpSite) === 1
    && !str_contains($yardDumpSite, '..');

$yardDumpRequest = bin2hex(random_bytes(8));
$yardDumpMethod = 'CLI';
$yardDumpPath = 'cli';
if (PHP_SAPI !== 'cli') {
    $method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    if (!is_string($method) || preg_match('/^[A-Z]{1,8}$/', $method) !== 1) {
        $method = 'GET';
    }
    $uri = $_SERVER['REQUEST_URI'] ?? '/';
    $path = '/';
    if (is_string($uri)) {
        $parsed = parse_url($uri, PHP_URL_PATH);
        if (is_string($parsed) && $parsed !== '') {
            $path = $parsed;
        }
    }
    $path = preg_replace('/[<>&\x00-\x1f]/', '', $path) ?? '/';
    $path = substr($path, 0, 180);
    if ($path === '' || str_contains($path, '..')) {
        $path = '/';
    }
    $yardDumpMethod = $method;
    $yardDumpPath = $path;
}
$yardDumpSeq = 0;

if (!function_exists('yard_dump_text')) {
    function yard_dump_text($var, int $depth = 0): string
    {
        if ($depth > 4) {
            return '...';
        }
        if ($var === null) {
            return 'null';
        }
        if (is_bool($var)) {
            return $var ? 'true' : 'false';
        }
        if (is_int($var) || is_float($var)) {
            return (string) $var;
        }
        if (is_string($var)) {
            return '"' . substr($var, 0, 500) . '"';
        }
        if (is_array($var)) {
            $parts = [];
            $count = 0;
            foreach ($var as $key => $value) {
                if ($count >= 20) {
                    $parts[] = '...';
                    break;
                }
                $label = is_int($key) ? (string) $key : '"' . substr((string) $key, 0, 40) . '"';
                $parts[] = $label . ': ' . yard_dump_text($value, $depth + 1);
                $count++;
            }
            return '[' . implode(', ', $parts) . ']';
        }
        if (is_object($var)) {
            return get_class($var);
        }
        return gettype($var);
    }
}

if (!function_exists('yard_dump_store')) {
    function yard_dump_store(string $text): void
    {
        global $yardDumpDir, $yardDumpSite, $yardDumpOk, $yardDumpRequest, $yardDumpMethod, $yardDumpPath, $yardDumpSeq;
        if (!$yardDumpOk) {
            return;
        }
        $yardDumpSeq++;
        if ($yardDumpSeq > 9999) {
            return;
        }
        $root = $yardDumpDir . '/' . $yardDumpSite;
        if (is_link($root)) {
            return;
        }
        if (!is_dir($root) && !mkdir($root, 0700, true) && !is_dir($root)) {
            return;
        }
        $base = realpath($yardDumpDir);
        $real = realpath($root);
        if ($base === false || $real === false || !str_starts_with($real . '/', $base . '/')) {
            return;
        }
        $id = gmdate('Ymd\THis') . '-' . $yardDumpRequest . '-' . sprintf('%04d', $yardDumpSeq);
        $record = [
            'id' => $id,
            'site' => $yardDumpSite,
            'request' => $yardDumpRequest,
            'method' => $yardDumpMethod,
            'path' => $yardDumpPath,
            'time' => gmdate('Y-m-d\TH:i:s\Z'),
            'text' => substr($text, 0, 4000),
        ];
        $json = json_encode($record, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE);
        if (!is_string($json)) {
            return;
        }
        $tmp = $real . '/.' . $id . '.part';
        if (file_put_contents($tmp, $json . "\n", LOCK_EX) === false) {
            return;
        }
        chmod($tmp, 0600);
        if (!rename($tmp, $real . '/' . $id . '.json')) {
            @unlink($tmp);
            return;
        }
        $names = [];
        foreach (glob($real . '/*.json') ?: [] as $path) {
            if (is_link($path)) {
                continue;
            }
            $baseName = basename($path);
            if (preg_match('/^[0-9]{8}T[0-9]{6}-[a-f0-9]{16}-[0-9]{4}\.json$/', $baseName) === 1) {
                $names[] = $baseName;
            }
        }
        sort($names);
        while (count($names) > 40) {
            $old = array_shift($names);
            $path = $real . '/' . $old;
            if (is_file($path) && !is_link($path)) {
                unlink($path);
            }
        }
    }
}

if (!function_exists('yard_dump_show')) {
    function yard_dump_show(string $text): void
    {
        if (PHP_SAPI === 'cli') {
            fwrite(STDOUT, $text . "\n");
            return;
        }
        echo '<pre class="yard-dump">' . htmlspecialchars($text, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') . '</pre>';
    }
}

if (!function_exists('dump')) {
    function dump(mixed ...$vars): mixed
    {
        foreach ($vars as $var) {
            $text = substr(yard_dump_text($var), 0, 4000);
            yard_dump_store($text);
            yard_dump_show($text);
        }
        return $vars[0] ?? null;
    }
}
