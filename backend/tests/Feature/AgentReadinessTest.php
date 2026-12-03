<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AgentReadinessTest extends TestCase
{
    use RefreshDatabase;

    public function test_homepage_and_agent_endpoints_meet_readiness_requirements(): void
    {
        $home = $this->get('/')->assertOk();
        $home->assertHeader('Link');
        $html = $home->getContent();

        $this->assertStringContainsString('<meta name="description"', $html);
        $this->assertStringContainsString('<link rel="canonical"', $html);
        $this->assertStringContainsString('application/ld+json', $html);
        $this->assertStringContainsString('"Organization"', $html);
        $this->assertStringContainsString('"sameAs"', $html);
        $this->assertStringContainsString('"SoftwareApplication"', $html);
        $this->assertStringContainsString('mailto:support@kamerakita.com', $html);
        $this->assertStringContainsString('/about', $html);
        $this->assertStringContainsString('/contact', $html);
        $this->assertStringContainsString('/terms', $html);
        $this->assertStringContainsString('navigator.modelContext.registerTool', $html);
        $this->assertStringContainsString('toolname="search_mobile_tasks"', $html);

        $md = $this->get('/', ['Accept' => 'text/markdown'])->assertOk();
        $this->assertStringContainsString('text/markdown', (string) $md->headers->get('Content-Type'));
        $this->assertStringContainsString('# KameraKita Mobile', $md->getContent());

        $this->get('/about')->assertOk();
        $this->get('/contact')->assertOk();
        $this->get('/terms')->assertOk();

        $sitemap = $this->get('/sitemap.xml')->assertOk();
        $this->assertStringContainsString('<urlset', $sitemap->getContent());
        $this->assertStringContainsString('/about', $sitemap->getContent());

        $llms = $this->get('/llms.txt')->assertOk();
        $this->assertStringContainsString('# KameraKita Mobile', $llms->getContent());

        $card = $this->get('/.well-known/mcp/server-card.json')->assertOk();
        $card->assertJsonStructure(['name', 'version', 'endpoint', 'capabilities', 'serverInfo']);

        $robots = file_get_contents(public_path('robots.txt'));
        $this->assertStringContainsString('Sitemap: https://mobile.kamerakita.com/sitemap.xml', (string) $robots);
        $this->assertStringContainsString('Content-Signal:', (string) $robots);
    }
}
