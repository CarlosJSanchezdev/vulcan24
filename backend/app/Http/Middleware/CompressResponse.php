<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class CompressResponse
{
    public function handle(Request $request, Closure $next): Response
    {
        $response = $next($request);

        if (!$this->shouldCompress($request, $response)) {
            return $response;
        }

        $content = $response->getContent();
        if ($content === false || $content === '') {
            return $response;
        }

        $acceptEncoding = (string) $request->headers->get('Accept-Encoding', '');
        $encoding = $this->pickEncoding($acceptEncoding);

        if ($encoding === null) {
            return $response;
        }

        $compressed = $this->compressContent($content, $encoding);
        if ($compressed === null) {
            return $response;
        }

        $response->setContent($compressed);
        $response->headers->set('Content-Encoding', $encoding);
        $response->headers->set('Vary', 'Accept-Encoding');
        $response->headers->set('Content-Length', (string) strlen($compressed));

        return $response;
    }

    private function shouldCompress(Request $request, Response $response): bool
    {
        if ($response->headers->has('Content-Encoding')) {
            return false;
        }

        $contentType = (string) $response->headers->get('Content-Type', '');
        if ($contentType === '') {
            return true;
        }

        $compressible = [
            'text/', 'application/json', 'application/javascript',
            'application/xml', 'image/svg+xml', 'application/manifest+json',
        ];

        foreach ($compressible as $prefix) {
            if (str_contains($contentType, $prefix)) {
                return true;
            }
        }

        return false;
    }

    private function pickEncoding(string $acceptEncoding): ?string
    {
        $acceptEncoding = strtolower($acceptEncoding);
        if (str_contains($acceptEncoding, 'br') && function_exists('brotli_compress')) {
            return 'br';
        }
        if (str_contains($acceptEncoding, 'gzip')) {
            return 'gzip';
        }
        if (function_exists('gzdeflate') && str_contains($acceptEncoding, 'deflate')) {
            return 'deflate';
        }
        return null;
    }

    private function compressContent(string $content, string $encoding): ?string
    {
        switch ($encoding) {
            case 'gzip':
                $compressed = gzencode($content, 6);
                return $compressed === false ? null : $compressed;
            case 'deflate':
                $compressed = gzdeflate($content, 6);
                return $compressed === false ? null : $compressed;
            case 'br':
                $compressed = brotli_compress($content, 6);
                return $compressed === false ? null : $compressed;
            default:
                return null;
        }
    }
}
