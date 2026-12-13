<?xml version="1.0" encoding="UTF-8"?>
<!-- Shared page shell of the website: the icon links, the navigation bar and the footer.
     Included by letters.xsl, persons.xsl, places.xsl, literature.xsl, manuscripts.xsl, objects.xsl and letter-to-html.xsl.
     The three static pages (index.html, html/explore.html, html/project.html) carry a
     hand-written copy of the same markup. Change them together. -->
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="2.0">

    <!-- $base: path from the generated page to the site root ('../' for html/*.html,
         '../../' for html/letters/*.html). $active: 'letters', 'persons', 'places',
         'literature', 'manuscripts', 'objects', 'explore', 'project' or empty. -->
    <!-- Favicon links for the page head. The icon is Laßberg's shield from Cod. Donaueschingen 74. -->
    <xsl:template name="site-icons">
        <xsl:param name="base" select="'../'"/>
        <link rel="icon" type="image/png" href="{$base}img/favicon.png"/>
        <link rel="apple-touch-icon" href="{$base}img/apple-touch-icon.png"/>
    </xsl:template>

    <xsl:template name="site-nav">
        <xsl:param name="base" select="'../'"/>
        <xsl:param name="active" select="''"/>
        <nav class="navbar navbar-expand-lg navbar-light site-nav sticky-top">
            <div class="container">
                <a class="navbar-brand" href="{$base}index.html">
                    <img class="brand-mark" src="{$base}img/lassberg-shield.png" width="145" height="160" alt=""/>
                    <xsl:text>The Laßberg Letters</xsl:text>
                </a>
                <button class="navbar-toggler" type="button" data-bs-toggle="collapse"
                    data-bs-target="#navbarNav" aria-controls="navbarNav" aria-expanded="false"
                    aria-label="Toggle navigation">
                    <span class="navbar-toggler-icon"></span>
                </button>
                <div class="collapse navbar-collapse" id="navbarNav">
                    <ul class="navbar-nav ms-auto">
                        <xsl:call-template name="site-nav-item">
                            <xsl:with-param name="href" select="concat($base, 'html/letters.html')"/>
                            <xsl:with-param name="label" select="'Letters'"/>
                            <xsl:with-param name="current" select="$active = 'letters'"/>
                        </xsl:call-template>
                        <xsl:call-template name="site-nav-item">
                            <xsl:with-param name="href" select="concat($base, 'html/persons.html')"/>
                            <xsl:with-param name="label" select="'Persons'"/>
                            <xsl:with-param name="current" select="$active = 'persons'"/>
                        </xsl:call-template>
                        <xsl:call-template name="site-nav-item">
                            <xsl:with-param name="href" select="concat($base, 'html/places.html')"/>
                            <xsl:with-param name="label" select="'Places'"/>
                            <xsl:with-param name="current" select="$active = 'places'"/>
                        </xsl:call-template>
                        <xsl:call-template name="site-nav-item">
                            <xsl:with-param name="href" select="concat($base, 'html/literature.html')"/>
                            <xsl:with-param name="label" select="'Literature'"/>
                            <xsl:with-param name="current" select="$active = 'literature'"/>
                        </xsl:call-template>
                        <xsl:call-template name="site-nav-item">
                            <xsl:with-param name="href" select="concat($base, 'html/manuscripts.html')"/>
                            <xsl:with-param name="label" select="'Manuscripts'"/>
                            <xsl:with-param name="current" select="$active = 'manuscripts'"/>
                        </xsl:call-template>
                        <xsl:call-template name="site-nav-item">
                            <xsl:with-param name="href" select="concat($base, 'html/objects.html')"/>
                            <xsl:with-param name="label" select="'Objects'"/>
                            <xsl:with-param name="current" select="$active = 'objects'"/>
                        </xsl:call-template>
                        <xsl:call-template name="site-nav-item">
                            <xsl:with-param name="href" select="concat($base, 'html/explore.html')"/>
                            <xsl:with-param name="label" select="'Explore'"/>
                            <xsl:with-param name="current" select="$active = 'explore'"/>
                        </xsl:call-template>
                        <xsl:call-template name="site-nav-item">
                            <xsl:with-param name="href" select="concat($base, 'html/project.html')"/>
                            <xsl:with-param name="label" select="'Project'"/>
                            <xsl:with-param name="current" select="$active = 'project'"/>
                        </xsl:call-template>
                    </ul>
                </div>
            </div>
        </nav>
    </xsl:template>

    <xsl:template name="site-nav-item">
        <xsl:param name="href"/>
        <xsl:param name="label"/>
        <xsl:param name="current" select="false()"/>
        <li class="nav-item">
            <a href="{$href}">
                <xsl:attribute name="class" select="if ($current) then 'nav-link active' else 'nav-link'"/>
                <xsl:if test="$current">
                    <xsl:attribute name="aria-current" select="'page'"/>
                </xsl:if>
                <xsl:value-of select="$label"/>
            </a>
        </li>
    </xsl:template>

    <!-- $note: optional page-specific line (a node sequence) shown above the footer columns. -->
    <xsl:template name="site-footer">
        <xsl:param name="base" select="'../'"/>
        <xsl:param name="note"/>
        <footer class="site-footer">
            <div class="container">
                <xsl:if test="$note">
                    <p><xsl:copy-of select="$note"/></p>
                </xsl:if>
                <div class="footer-logos">
                    <a href="https://dhbern.github.io/content/projects/lassberg/index.html"><img src="{$base}img/logos/dh-bern.png" alt="Digital Humanities, Universität Bern"/></a>
                    <a href="https://www.linglit.tu-darmstadt.de/institutlinglit/fachgebiete/digitale_editorik_und_kulturgeschichte_des_mittelalters/index.de.jsp"><img src="{$base}img/logos/tu-darmstadt.svg" alt="Technische Universität Darmstadt"/></a>
                    <a href="https://www.adwmainz.de/forschung/projekte/details/bridging-the-gap-die-lassberg-korrespondenz.html"><img class="logo-seal" src="{$base}img/logos/adw-mainz.svg" alt="Akademie der Wissenschaften und der Literatur | Mainz"/></a>
                    <p>Funded by the Swiss National Science Foundation (SNSF) and the Deutsche Forschungsgemeinschaft (DFG).</p>
                </div>
                <div class="row gy-4">
                    <div class="col-lg-4 col-md-6">
                        <p class="footer-title">The Laßberg Letters</p>
                        <p>Edition of the research project <a href="{$base}html/project.html">Bridging the Gap</a>.
                            The site is in a beta stage, and its texts can still change.</p>
                    </div>
                    <div class="col-lg-4 col-md-6">
                        <p class="footer-head">Contact</p>
                        <ul>
                            <li><a href="https://www.dh.unibe.ch/about_us/people/prof_dr_hodel_tobias/index_eng.html">Prof. Dr. Tobias Hodel</a>, Universität Bern</li>
                            <li><a href="https://www.linglit.tu-darmstadt.de/institutlinglit/fachgebiete/digitale_editorik_und_kulturgeschichte_des_mittelalters/index.de.jsp">Prof. Dr. Michael Schonhardt</a>, Technische Universität Darmstadt and Akademie der Wissenschaften und der Literatur | Mainz</li>
                            <li><a href="{$base}html/project.html#contact">Addresses</a></li>
                        </ul>
                    </div>
                    <div class="col-lg-4 col-md-6">
                        <p class="footer-head">Resources</p>
                        <ul>
                            <li><a href="https://github.com/michaelscho/lassberg">Repository on GitHub</a></li>
                            <li><a href="https://www.zotero.org/groups/6109140/joseph_von_laberg/library">Bibliography on Zotero</a></li>
                            <li><a href="https://github.com/michaelscho/lassberg/blob/main/analysis/Jupyter%20Notebooks/lassberg-letters.ipynb">Data analysis notebook</a></li>
                        </ul>
                    </div>
                </div>
            </div>
        </footer>
    </xsl:template>

</xsl:stylesheet>
