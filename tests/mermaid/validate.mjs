// Parse and render every diagram in putior's Mermaid corpus in headless
// Chromium, on every Mermaid version listed in package.json, with Mermaid's
// defaults and with the configuration the pkgdown site and the sandbox use.
//
//   Rscript tests/mermaid/generate-corpus.R tests/mermaid/corpus   # from the repo root
//   node tests/mermaid/validate.mjs tests/mermaid/corpus
//
// A case fails when generating it raised an R error, when Mermaid cannot
// parse or render it, when the rendered SVG does not draw exactly the nodes
// Mermaid parsed (Mermaid 12 drops some nodes without an error), or when the
// nodes differ from what putior defined: phantom nodes from an edge to an id
// that was never defined, two definitions of one id, fewer nodes than the
// workflow has, or class/click lines aimed at ids that do not exist. It also
// fails when Mermaid parses fewer edges than the diagram has "-->" lines
// (its lexer can swallow a line without an error), and, for a case that
// lists expected_texts, when a label does not show one of them as written
// (Mermaid can cut the end off an entity without an error). When the
// diagram's frontmatter sets a look, every node that carries a data-look
// attribute (Mermaid 11.17.2 and later) must have it, and labels listed in
// wide_texts must be found and drawn wider than Mermaid 12's 120px wrapping width.
// The drawn title and the SVG's <title> and <desc> must show the expected
// title, accTitle and accDescr text, every click line must give its node a link, and expected
// tooltips must show as written. Every drawn node must carry exactly the
// style classes (names ending in "Style") that the workflow gives it, so that
// a node a class line leaves out or names wrongly, or a class Mermaid does
// not apply, is noticed; the check compares class names, not colours. Every
// subgraph the diagram defines must be drawn as a box. With node styles, every
// subgraph must be drawn without a fill, so that its nodes show on the page
// their theme is made for, and with a border of at least 3:1 against a white
// page and GitHub's dark page (#0d1117), its opacity included; the class
// sourceFile that does this may name only subgraphs. A subgraph colour that
// mermaid_config sets must be drawn instead. Without node styles, subgraphs
// keep a fill.
//
// A case whose manifest entry lists must_fail kinds is over one of
// Mermaid's limits on purpose and must fail with only those kinds, with
// its must_fail_message (or one of them), on every version and configuration; if it draws
// anywhere, the check fails, because putior's warning would then be wrong.
//
// Cases in expected-failures.json are known bugs. Each entry names its issue
// and the kinds of problem it is known to cause ("generate", "parse",
// "render", "nodes", "edges", "subgraphs", "text", "look", "wrap",
// "limit", "click", "style"). A listed case counts as a known failure only if all its
// problems are of those kinds; a problem of a different kind fails the run
// (a new problem of a listed kind does not). A listed case that passes also
// fails the run, so the list is kept up to date as the bugs are fixed.
//
// Mermaid 13 is a rewrite with another interface and other SVG: checkInPage()
// reads its nodes and edges from mermaid.prepare(), and its node ids, labels,
// links and tooltips from data-id, <text>, <a> and <title> elements. A link
// it does not draw is a problem ("click"), and so is a look it ignores
// ("look"); its other warnings are not reported.
//
// MERMAID_EXTRA_ALIASES (comma-separated) adds packages installed in
// node_modules but not listed in package.json, e.g. the scheduled run's
// "mermaid-latest".

import { chromium } from 'playwright-core';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const harnessDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(harnessDir, '..', '..');
const corpusDir = path.resolve(process.argv[2] ?? path.join(harnessDir, 'corpus'));
const caseTimeoutMs = 60_000;

const readJson = (file) => JSON.parse(fs.readFileSync(file, 'utf8'));

// Every dependency that is an alias of mermaid, e.g. "mermaid-12.1.0": "npm:mermaid@12.1.0"
const aliases = Object.entries(readJson(path.join(harnessDir, 'package.json')).dependencies)
  .filter(([, spec]) => spec.startsWith('npm:mermaid@'))
  .map(([alias]) => alias);
for (const extraAlias of (process.env.MERMAID_EXTRA_ALIASES ?? '').split(',')) {
  if (extraAlias.trim() !== '') aliases.push(extraAlias.trim());
}
const mermaidVersions = aliases.map((alias) => ({
  alias,
  version: readJson(path.join(harnessDir, 'node_modules', alias, 'package.json')).version,
  script: path.join(harnessDir, 'node_modules', alias, 'dist', 'mermaid.min.js'),
}));

// The site, the sandbox and the scripts that render the cheatsheet images
// and the demo GIF pin a Mermaid version; it must be one of the tested ones.
// Each file must have a pin, or the check would switch itself off.
const pinnedFiles = [
  '_pkgdown.yml',
  'inst/shiny/putior-sandbox/app.R',
  'inst/cheatsheet/generate-diagrams.R',
  'inst/examples/create-demo-gif.R',
];
const setupProblems = [];
for (const pinnedFile of pinnedFiles) {
  const text = fs.readFileSync(path.join(repoRoot, pinnedFile), 'utf8');
  const pins = [...text.matchAll(/mermaid@(\d+\.\d+\.\d+)/g)].map((match) => match[1]);
  if (pins.length === 0) {
    setupProblems.push(`${pinnedFile} has no exact mermaid@x.y.z pin`);
  }
  for (const pin of pins) {
    if (!mermaidVersions.some((entry) => entry.version === pin)) {
      setupProblems.push(`${pinnedFile} pins mermaid@${pin}, which package.json does not test`);
    }
  }
}

// Mermaid's own defaults, and the configuration of the pkgdown site
// (_pkgdown.yml) and the sandbox (inst/shiny/putior-sandbox/app.R).
const mermaidConfigs = {
  default: { startOnLoad: false, securityLevel: 'strict' },
  site: {
    startOnLoad: false,
    securityLevel: 'strict',
    layout: 'dagre',
    look: 'classic',
    theme: 'default',
    flowchart: { htmlLabels: true, curve: 'linear', wrappingWidth: 200, minNodeWidth: 0 },
  },
};

const manifest = readJson(path.join(corpusDir, 'manifest.json'));
const expectedFailures = readJson(path.join(harnessDir, 'expected-failures.json'));
const problemKinds = ['generate', 'parse', 'render', 'nodes', 'edges', 'subgraphs', 'text', 'look', 'wrap', 'limit', 'click', 'style'];

for (const [caseName, expected] of Object.entries(expectedFailures)) {
  if (!manifest.some((entry) => entry.name === caseName)) {
    setupProblems.push(`expected-failures.json lists "${caseName}", which is not in the corpus`);
  }
  if (!expected.issue || !Array.isArray(expected.problems) ||
      expected.problems.some((kind) => !problemKinds.includes(kind))) {
    setupProblems.push(`expected-failures.json entry "${caseName}" needs an "issue" and "problems" from ${problemKinds.join(', ')}`);
  }
}

// Runs in the page: parse, collect Mermaid's nodes, render, compare the
// nodes drawn in the SVG with the nodes Mermaid parsed.
async function checkInPage({ code, clickIds }) {
  // One line per error: Mermaid's parse errors end with "Expecting ...,
  // got 'end'", and frontmatter (YAML) errors quote the line as " 1 | title: ...".
  const summarize = (error) => {
    const lines = String(error?.message ?? error).split('\n').filter((line) => line.trim() !== '');
    const unexpectedToken = (lines[lines.length - 1] ?? '').match(/got '[^']*'$/);
    if (lines.length > 1 && unexpectedToken) return `${lines[0]} ${unexpectedToken[0]}`;
    const sourceLine = lines.find((line) => /^\s*\d+ \|/.test(line));
    if (sourceLine) return `${lines[0]} in "${sourceLine.trim()}"`;
    return (lines[0] ?? '').slice(0, 300);
  };
  const result = {
    problems: [], vertexIds: null, edgeCount: null, labelLines: null, labelWidths: null, looks: null,
    accTitle: null, accDescr: null, title: null, clickLinks: null, titleAttributes: null,
    drawnIds: null, nodeStyles: null, subgraphShapes: null, lookIgnored: null, linksRead: null,
  };
  // Mermaid 13 removed mermaidAPI; prepare() gives its parsed model
  const hasPrepare = !mermaid.mermaidAPI && typeof mermaid.prepare === 'function';
  try {
    await mermaid.parse(code);
  } catch (error) {
    result.problems.push(`parse: ${summarize(error)}`);
    return result;
  }
  try {
    if (hasPrepare) {
      const { model } = (await mermaid.prepare(code)).parse;
      result.vertexIds = model.vertices.map((vertex) => vertex.id);
      result.edgeCount = model.edges.length;
      // Whether Mermaid read a link for every node that a click line names;
      // it may still refuse to draw it
      result.linksRead = (clickIds ?? []).map((id) => Boolean(model.vertices.find((vertex) => vertex.id === id)?.link));
    } else {
      const diagram = await mermaid.mermaidAPI.getDiagramFromText(code);
      const vertices = diagram.db.getVertices();
      result.vertexIds = vertices instanceof Map ? [...vertices.keys()] : Object.keys(vertices);
      // The link of every node that a click line names; null if Mermaid did
      // not read the click line (its lexer can swallow it, #47)
      result.clickLinks = (clickIds ?? []).map((id) => {
        const vertex = vertices instanceof Map ? vertices.get(id) : vertices[id];
        return vertex?.link ?? null;
      });
      result.edgeCount = diagram.db.getEdges().length;
    }
  } catch (error) {
    result.problems.push(`parse: reading the parsed nodes failed: ${summarize(error)}`);
    return result;
  }
  const container = document.createElement('div');
  try {
    window.renderCounter = (window.renderCounter ?? 0) + 1;
    const { svg, warnings } = await mermaid.render(`putior-check-${window.renderCounter}`, code);
    // Parse as HTML, the way a page inserts it: labels hold HTML such as <br>,
    // which an XML parser rejects.
    container.innerHTML = svg;
    const svgRoot = container.querySelector('svg');
    if (svgRoot.getAttribute('aria-roledescription') === 'error') {
      result.problems.push('render: Mermaid drew its error diagram');
    } else if (svg.includes('Maximum text size in diagram exceeded')) {
      result.problems.push('render: text is over maxTextSize, Mermaid drew a placeholder');
    } else {
      // Computed styles and text widths need the SVG in the page
      document.body.appendChild(container);
      // Node elements have ids ending in "flowchart-<node id>-<n>" on 11.x
      // and 12.x (12.x puts the SVG id in front). Mermaid 12 can draw a
      // subgraph box in place of a node, so compare the ids, not the count.
      // Mermaid 13 writes the node id as data-id instead.
      const drawnIds = [];
      result.drawnIds = drawnIds;
      // The putior styles (classDef names end in "Style") on each drawn node
      result.nodeStyles = [];
      for (const nodeElement of svgRoot.querySelectorAll('g.node')) {
        if (hasPrepare) {
          drawnIds.push(nodeElement.getAttribute('data-id') ?? '<node without data-id>');
        } else {
          const match = (nodeElement.id ?? '').match(/flowchart-(.+)-\d+$/);
          drawnIds.push(match ? match[1] : `<element id "${nodeElement.id}">`);
        }
        result.nodeStyles.push([...nodeElement.classList].filter((name) => name.endsWith('Style')));
      }
      const notDrawn = result.vertexIds.filter((id) => !drawnIds.includes(id));
      const notParsed = drawnIds.filter((id) => !result.vertexIds.includes(id));
      if (notDrawn.length > 0) result.problems.push(`render: parsed but not drawn: ${notDrawn.join(', ')}`);
      if (notParsed.length > 0) result.problems.push(`render: drawn but not parsed: ${notParsed.join(', ')}`);
      if (drawnIds.length !== new Set(drawnIds).size) result.problems.push('render: a node is drawn twice');
      // Tooltips of click lines end up in title attributes, in Mermaid 13 in
      // a <title> element of the node
      result.titleAttributes = hasPrepare
        ? [...svgRoot.querySelectorAll('g.node > title')].map((element) => element.textContent)
        : [...svgRoot.querySelectorAll('[title]')].map((element) => element.getAttribute('title'));
      if (hasPrepare) {
        // The link drawn on the node, not the one in the model, which keeps
        // links that Mermaid 13 refuses to draw
        const nodeElements = [...svgRoot.querySelectorAll('g.node')];
        result.clickLinks = (clickIds ?? []).map((id) => nodeElements
          .find((element) => element.getAttribute('data-id') === id)
          ?.querySelector('a[href]')?.getAttribute('href') ?? null);
        result.lookIgnored = warnings.some((warning) => warning.code === 'LOOK_REMOVED');
      }
      // Screen reader text from accTitle and accDescr
      result.accTitle = svgRoot.querySelector(':scope > title')?.textContent ?? null;
      result.accDescr = svgRoot.querySelector(':scope > desc')?.textContent ?? null;
      // The frontmatter title, drawn above the diagram
      result.title = svgRoot.querySelector('[class*="TitleText"]')?.textContent ?? null;
      // The look each node was drawn in; Mermaid 11.12.0 does not record it
      result.looks = [...new Set([...svgRoot.querySelectorAll('g.node')]
        .map((nodeElement) => nodeElement.getAttribute('data-look'))
        .filter((look) => look !== null))];
      // The text of every label (nodes, edge labels, subgraph titles), but
      // not the title. Mermaid 11 and 12 draw them as HTML in both
      // configurations; their SVG text labels are not collected.
      // Mermaid 13 draws every label as SVG text. A tspan with an x starts a
      // line, one without continues it (bold text, for example).
      if (hasPrepare) {
        const textLabels = [...svgRoot.querySelectorAll('text')].filter((label) => !label.matches('[class*="TitleText"]'));
        result.labelLines = textLabels.map((label) => {
          const lines = [''];
          for (const child of label.childNodes) {
            if (child.nodeName === 'tspan' && child.hasAttribute('x')) lines.push('');
            lines[lines.length - 1] += child.textContent;
          }
          return lines.map((line) => line.replace(/\s+/g, ' ').trim()).filter((line) => line !== '');
        });
        result.labelWidths = textLabels.map((label) => label.getBBox().width);
      } else {
        const htmlLabels = [...svgRoot.querySelectorAll('foreignObject')];
        result.labelLines = htmlLabels.map((label) => [label.textContent.replace(/\s+/g, ' ').trim()]);
        result.labelWidths = htmlLabels.map((label) => Number(label.getAttribute('width')));
      }
      // The fill and border each subgraph box is drawn with: one rect in the
      // classic and neo looks. (The hand-drawn look draws paths and its fill
      // as hatched strokes, which this does not read; no case uses that
      // look.) A border counts only with a width, and with its opacity.
      result.subgraphShapes = [...svgRoot.querySelectorAll('g.cluster')].map((cluster) => {
        const styles = [...cluster.querySelectorAll('rect, path')]
          .filter((shape) => !shape.closest('.cluster-label'))
          .map((shape) => getComputedStyle(shape));
        const filled = styles.find((style) => style.fill !== 'none' && Number(style.fillOpacity) > 0);
        const bordered = styles.find((style) => style.stroke !== 'none' && parseFloat(style.strokeWidth) > 0
          && Number(style.strokeOpacity) > 0);
        return {
          shapes: styles.length,
          fill: filled ? filled.fill : 'none',
          stroke: bordered ? bordered.stroke : 'none',
          strokeOpacity: bordered ? Number(bordered.strokeOpacity) : 1,
        };
      });
    }
  } catch (error) {
    result.problems.push(`render: ${summarize(error)}`);
  } finally {
    container.remove();
  }
  return result;
}

const duplicatesOf = (ids) => [...new Set(ids.filter((id, index) => ids.indexOf(id) !== index))];

const definedIdsOf = (entry) => [...entry.defined_node_ids, ...entry.defined_artifact_ids];

// Checks that need only the manifest, not Mermaid: they run once per case,
// also for cases that Mermaid cannot parse.
function checkManifest(entry) {
  const problems = [];
  const definedIds = definedIdsOf(entry);
  const duplicates = duplicatesOf(definedIds);
  if (duplicates.length > 0) problems.push(`nodes: defined more than once: ${duplicates.join(', ')}`);
  const shownNodeCount = new Set(entry.defined_node_ids).size;
  if (shownNodeCount !== entry.expected_node_count) {
    problems.push(`nodes: the workflow has ${entry.expected_node_count} distinct ids, the diagram defines ${shownNodeCount} nodes`);
  }
  const strayReferences = [...new Set(entry.referenced_ids.filter((id) => !definedIds.includes(id)))];
  if (strayReferences.length > 0) problems.push(`nodes: class or click line for an undefined id: ${strayReferences.join(', ')}`);
  if (entry.expects_clicks) {
    const unclicked = entry.defined_node_ids.filter((id) => !(entry.click_ids ?? []).includes(id));
    if (unclicked.length > 0) problems.push(`click: no click line for ${unclicked.join(', ')}`);
  }
  // The generator could not work out the nodes' styles: its ids differ from
  // the diagram's
  if (entry.expected_styles_error) problems.push(`nodes: ${entry.expected_styles_error}`);
  const duplicateSubgraphs = duplicatesOf(entry.defined_subgraph_ids);
  if (duplicateSubgraphs.length > 0) problems.push(`subgraphs: defined more than once: ${duplicateSubgraphs.join(', ')}`);
  const notSubgraphs = [...new Set((entry.subgraph_class_ids ?? []).filter((id) => !entry.defined_subgraph_ids.includes(id)))];
  if (notSubgraphs.length > 0) problems.push(`subgraphs: the class sourceFile names ids that are not subgraphs: ${notSubgraphs.join(', ')}`);
  return problems;
}

// WCAG 2.1 contrast of a computed colour ("rgb(r, g, b)" or "rgba(r, g, b,
// a)", laid over the page when it is transparent) against a page "#rrggbb"
function contrastOnPage(computedColour, pageHex, opacity = 1) {
  const parts = computedColour.match(/^rgba?\(([\d.]+), ([\d.]+), ([\d.]+)(?:, ([\d.]+))?\)$/);
  if (!parts) return null;
  const page = [1, 3, 5].map((start) => parseInt(pageHex.slice(start, start + 2), 16));
  const alpha = (parts[4] === undefined ? 1 : Number(parts[4])) * opacity;
  const colour = [1, 2, 3].map((index) => alpha * Number(parts[index]) + (1 - alpha) * page[index - 1]);
  const luminance = (rgb) => {
    const [red, green, blue] = rgb.map((channel) => {
      const value = channel / 255;
      return value <= 0.03928 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
    });
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
  };
  const [lighter, darker] = [luminance(colour), luminance(page)].sort((a, b) => b - a);
  return (lighter + 0.05) / (darker + 0.05);
}

// A hex colour ("#rgb", "#rgba", "#rrggbb" or "#rrggbbaa") as the computed colour
// Chromium gives for it: "rgb(r, g, b)", or "rgba(r, g, b, a)" with a
// transparency, whose alpha Chromium writes in as few decimals as name the
// same byte (0x80 is 0.5)
function computedOf(hex) {
  const digits = hex.length <= 5 ? [...hex.slice(1)].map((digit) => digit + digit).join('') : hex.slice(1);
  const [red, green, blue, alpha] = [0, 2, 4, 6].map((start) => parseInt(digits.slice(start, start + 2), 16));
  if (Number.isNaN(alpha) || alpha === 255) return `rgb(${red}, ${green}, ${blue})`;
  const decimals = [1, 2, 3].map((places) => Number((alpha / 255).toFixed(places)))
    .find((value) => Math.round(value * 255) === alpha) ?? alpha / 255;
  return `rgba(${red}, ${green}, ${blue}, ${decimals})`;
}

// Every subgraph is drawn as a box, with the fill and border the manifest
// gives: a colour that mermaid_config sets, or "none" for no fill or no
// border; "none" and "contrast" (a border of 3:1 against both pages) with
// node styles; else "mermaid", Mermaid's own, of which only the fill is
// checked (it must have one)
function compareSubgraphs(entry, subgraphShapes) {
  const defined = (entry.defined_subgraph_ids ?? []).length;
  if (defined === 0) return [];
  if (subgraphShapes.length === 0) return ['subgraphs: none drawn, though the diagram defines subgraphs'];
  const problems = [];
  if (subgraphShapes.length !== defined) problems.push(`subgraphs: ${subgraphShapes.length} drawn, ${defined} defined`);
  const boxes = subgraphShapes.filter((shape) => shape.shapes > 0);
  if (boxes.length < subgraphShapes.length) {
    problems.push(`subgraphs: ${subgraphShapes.length - boxes.length} of ${subgraphShapes.length} drawn without a box`);
  }
  const fills = boxes.map((shape) => shape.fill);
  const fillWanted = entry.subgraph_fill ?? 'mermaid';
  if (fillWanted === 'mermaid') {
    const unfilled = fills.filter((fill) => fill === 'none');
    if (unfilled.length > 0) problems.push(`subgraphs: ${unfilled.length} of ${fills.length} drawn without a fill, not with Mermaid's own`);
  } else {
    const wanted = fillWanted === 'none' ? 'none' : computedOf(fillWanted);
    const other = fills.filter((fill) => fill !== wanted);
    if (other.length > 0) {
      problems.push(`subgraphs: ${other.length} of ${fills.length} drawn with the fill ${[...new Set(other)].join(', ')}, not ${wanted}`);
    }
  }
  const borderWanted = entry.subgraph_border ?? 'mermaid';
  const borderOf = (shape) => (shape.strokeOpacity < 1 ? `${shape.stroke} at opacity ${shape.strokeOpacity}` : shape.stroke);
  if (borderWanted === 'contrast') {
    for (const page of ['#ffffff', '#0d1117']) {
      const faint = [...new Set(boxes.filter((shape) => !(contrastOnPage(shape.stroke, page, shape.strokeOpacity) >= 3))
        .map(borderOf))];
      if (faint.length > 0) problems.push(`subgraphs: border ${faint.join(', ')} has less than 3:1 against ${page}`);
    }
  } else if (borderWanted === 'none') {
    const other = [...new Set(boxes.filter((shape) => shape.stroke !== 'none').map(borderOf))];
    if (other.length > 0) problems.push(`subgraphs: border ${other.join(', ')}, not none`);
  } else if (borderWanted !== 'mermaid') {
    const other = [...new Set(boxes.filter((shape) => shape.stroke !== computedOf(borderWanted) || shape.strokeOpacity < 1)
      .map(borderOf))];
    if (other.length > 0) problems.push(`subgraphs: border ${other.join(', ')}, not ${computedOf(borderWanted)}`);
  }
  return problems;
}

// Compare the nodes Mermaid parsed with the ids putior defined
function compareNodes(entry, vertexIds) {
  const problems = [];
  const definedIds = definedIdsOf(entry);
  const phantoms = vertexIds.filter((id) => !definedIds.includes(id));
  if (phantoms.length > 0) problems.push(`nodes: used but never defined: ${phantoms.join(', ')}`);
  const missing = [...new Set(definedIds.filter((id) => !vertexIds.includes(id)))];
  if (missing.length > 0) problems.push(`nodes: defined but not parsed: ${missing.join(', ')}`);
  return problems;
}

// Every "-->" line of the diagram must be an edge Mermaid parsed
function compareEdges(entry, edgeCount) {
  return edgeCount === entry.expected_edge_count
    ? []
    : [`edges: the diagram has ${entry.expected_edge_count} edge lines, Mermaid parsed ${edgeCount} edges`];
}

// Every drawn node must carry exactly the style classes the workflow gives
// it. Only drawn nodes are compared: a node that is not drawn is a render
// problem already.
function compareStyles(entry, drawnIds, nodeStyles) {
  if (!Object.hasOwn(entry, 'expected_node_styles')) {
    return ['style: the manifest gives no expected_node_styles; write the corpus with this generate-corpus.R'];
  }
  const expected = entry.expected_node_styles;
  const wrong = [];
  drawnIds.forEach((id, index) => {
    // hasOwn: an id such as constructor must not find Object.prototype's
    const want = [...(Object.hasOwn(expected, id) ? expected[id] : [])].sort();
    const got = [...new Set(nodeStyles[index])].sort();
    if (want.join(' ') !== got.join(' ')) {
      wrong.push(`${id} (${got.length > 0 ? got.join(' ') : 'no style'} instead of ${want.length > 0 ? want.join(' ') : 'no style'})`);
    }
  });
  if (wrong.length === 0) return [];
  const shown = wrong.slice(0, 10).join(', ');
  const more = wrong.length > 10 ? ` and ${wrong.length - 10} more` : '';
  return [`style: ${wrong.length} drawn node${wrong.length === 1 ? '' : 's'} with other styles than the workflow gives: ${shown}${more}`];
}

// The look set in the frontmatter must be the look Mermaid drew
function compareLook(entry, looks, lookIgnored) {
  if (!entry.expected_look) return [];
  if (lookIgnored) return [`look: Mermaid ignores looks, so also "${entry.expected_look}"`];
  if (lookIgnored === false && looks.length === 0) return ['look: Mermaid does not say which look it drew'];
  const otherLooks = looks.filter((look) => look !== entry.expected_look);
  return otherLooks.length > 0
    ? [`look: the frontmatter sets "${entry.expected_look}", Mermaid drew ${otherLooks.map((look) => `"${look}"`).join(', ')}`]
    : [];
}

// The drawn title and the SVG's <title> and <desc> must show the title,
// accTitle and accDescr as written
function compareTitles(entry, result) {
  // ASCII whitespace only: JavaScript's \s also matches U+2028 and U+2029,
  // which putior must replace (#104)
  const normalize = (text) => (text ?? '').replace(/[ \t\n\r\f\v]+/g, ' ').replace(/^ | $/g, '');
  // Characters outside printable ASCII as \uXXXX, so that a U+2028 shows
  const show = (text) => JSON.stringify(text)
    .replace(/[^\x20-\x7e]/g, (character) => `\\u${character.charCodeAt(0).toString(16).padStart(4, '0')}`);
  const problems = [];
  const fields = [['expected_title', 'title'], ['expected_acc_title', 'accTitle'], ['expected_acc_descr', 'accDescr']];
  for (const [field, element] of fields) {
    if (entry[field] === undefined) continue;
    if (normalize(result[element]) !== normalize(entry[field])) {
      problems.push(`text: ${element} shows ${show(result[element])}, expected ${show(entry[field])}`);
    }
  }
  return problems;
}

// The index of the first label that shows a text, -1 if none does. Between two
// lines of a label the text may have a space (Mermaid wrapped it there) or
// nothing (a <br>). The two cannot be told apart in Mermaid 13's SVG, so a
// text that differs from the label only by a space at a line break is taken
// for shown; Mermaid 11 and 12 labels are one line here and compared exactly.
function indexOfLabel(labelLines, text) {
  const wanted = text.replace(/\s+/g, ' ').trim();
  return labelLines.findIndex((lines) => {
    let rest = wanted;
    for (const line of lines) {
      if (!rest.startsWith(line)) return false;
      rest = rest.slice(line.length).replace(/^ /, '');
    }
    return rest === '';
  });
}

// Labels that the frontmatter's wrapping width keeps on one line must be
// wider than the 120px at which Mermaid 12 would wrap them
function compareWidths(entry, labelLines, labelWidths) {
  const quote = (texts) => texts.map((text) => JSON.stringify(text)).join(', ');
  const wideTexts = entry.wide_texts ?? [];
  const problems = [];
  const notFound = wideTexts.filter((text) => indexOfLabel(labelLines, text) < 0);
  if (notFound.length > 0) problems.push(`wrap: no label to measure for ${quote(notFound)}`);
  const narrow = wideTexts.filter((text) => {
    const index = indexOfLabel(labelLines, text);
    return index >= 0 && !(labelWidths[index] > 120);
  });
  if (narrow.length > 0) problems.push(`wrap: drawn 120px wide or less: ${quote(narrow)}`);
  return problems;
}

// Every click line must give its node a link, and the expected tooltips
// must show as written
function compareClicks(entry, result) {
  const problems = [];
  const noLink = (id, index) => !result.clickLinks?.[index];
  const notRead = (entry.click_ids ?? []).filter((id, index) => noLink(id, index) && !result.linksRead?.[index]);
  const notDrawn = (entry.click_ids ?? []).filter((id, index) => noLink(id, index) && result.linksRead?.[index]);
  if (notRead.length > 0) problems.push(`click: no link on ${notRead.join(', ')} (click line not read)`);
  if (notDrawn.length > 0) problems.push(`click: no link on ${notDrawn.join(', ')} (click line read, link not drawn)`);
  const missingTips = (entry.expected_tooltips ?? []).filter((tip) => !(result.titleAttributes ?? []).includes(tip));
  if (missingTips.length > 0) problems.push(`click: no tooltip shows ${missingTips.map((tip) => JSON.stringify(tip)).join(', ')}`);
  return problems;
}

// Every expected text must be the whole text of one label
function compareTexts(entry, labelLines) {
  const notShown = (entry.expected_texts ?? [])
    .filter((text) => indexOfLabel(labelLines, text) < 0);
  return notShown.length > 0
    ? [`text: no label shows ${notShown.map((text) => JSON.stringify(text)).join(', ')}`]
    : [];
}

// One page per Mermaid version and configuration
async function openPage(browser, mermaidVersion, config) {
  const page = await browser.newPage();
  await page.setContent('<!doctype html><html><body></body></html>');
  await page.addScriptTag({ path: mermaidVersion.script });
  await page.evaluate((config) => mermaid.initialize(config), config);
  return page;
}

const problemsByCase = new Map(manifest.map((entry) => [entry.name, []]));
for (const entry of manifest) {
  if (entry.error) {
    problemsByCase.get(entry.name).push(`R generate: ${entry.error}`);
  } else {
    for (const problem of checkManifest(entry)) problemsByCase.get(entry.name).push(`corpus ${problem}`);
  }
}

const browser = await chromium.launch();
try {
  for (const mermaidVersion of mermaidVersions) {
    for (const [configName, config] of Object.entries(mermaidConfigs)) {
      const label = `${mermaidVersion.version}/${configName}`;
      let page = await openPage(browser, mermaidVersion, config);
      for (const entry of manifest) {
        if (entry.error) continue;
        const code = fs.readFileSync(path.join(corpusDir, entry.file), 'utf8');
        let timer;
        const timeout = new Promise((resolve) => {
          timer = setTimeout(() => resolve(null), caseTimeoutMs);
        });
        const result = await Promise.race([
          page.evaluate(checkInPage, { code, clickIds: entry.click_ids ?? [] }), timeout,
        ]);
        clearTimeout(timer);
        const problems = [];
        if (result === null) {
          problems.push(`render: no result after ${caseTimeoutMs / 1000} s`);
          await page.close();
          page = await openPage(browser, mermaidVersion, config);
        } else {
          problems.push(...result.problems);
          if (result.vertexIds) problems.push(...compareNodes(entry, result.vertexIds));
          if (result.edgeCount !== null) problems.push(...compareEdges(entry, result.edgeCount));
          if (result.clickLinks) problems.push(...compareClicks(entry, result));
          if (result.labelLines) problems.push(...compareTexts(entry, result.labelLines));
          if (result.labelLines) problems.push(...compareWidths(entry, result.labelLines, result.labelWidths));
          if (result.looks) problems.push(...compareLook(entry, result.looks, result.lookIgnored));
          if (result.nodeStyles && !entry.expected_styles_error) {
            problems.push(...compareStyles(entry, result.drawnIds, result.nodeStyles));
          }
          if (result.labelLines) problems.push(...compareTitles(entry, result));
          if (result.subgraphShapes) problems.push(...compareSubgraphs(entry, result.subgraphShapes));
        }
        for (const problem of problems) problemsByCase.get(entry.name).push(`${label} ${problem}`);
        // An over-limit case must fail for that reason here, too
        const limitMessages = [entry.must_fail_message ?? []].flat();
        if (limitMessages.length > 0 && !problems.some((problem) => limitMessages.some((message) => problem.includes(message)))) {
          problemsByCase.get(entry.name).push(`${label} limit: drew or failed otherwise, although it is over a Mermaid limit ("${limitMessages.join('" or "')}" expected)`);
        }
      }
      await page.close();
    }
  }
} finally {
  await browser.close();
}

// "<where> <kind>: <message>" -> kind
const kindOf = (problem) => problem.split(' ')[1].replace(/:$/, '');

let failureCount = setupProblems.length;
for (const problem of setupProblems) console.log(`SETUP  ${problem}`);
const counts = { PASS: 0, XFAIL: 0, FAIL: 0, XPASS: 0 };
for (const entry of manifest) {
  const problems = problemsByCase.get(entry.name);
  // A case over one of Mermaid's limits must fail, and only in that way
  // (#56); it is then counted like a known failure
  const expected = expectedFailures[entry.name] ??
    (entry.must_fail ? { issue: 'over a Mermaid limit', problems: entry.must_fail } : undefined);
  const unexpectedProblems = expected
    ? problems.filter((problem) => !expected.problems.includes(kindOf(problem)))
    : problems;
  let status;
  if (problems.length === 0) status = expected ? 'XPASS' : 'PASS';
  else if (!expected) status = 'FAIL';
  else status = unexpectedProblems.length > 0 ? 'FAIL' : 'XFAIL';
  counts[status] += 1;
  if (status === 'FAIL' || status === 'XPASS') failureCount += 1;
  console.log(`${status.padEnd(6)} ${entry.name}${expected ? `  (${expected.issue})` : ''}`);
  if (status === 'XPASS') console.log('         passes now: remove it from expected-failures.json');
  if (status === 'FAIL' && expected) {
    console.log(`         known failure (${expected.problems.join(', ')}), but it also has other problems:`);
  }
  // Same problem on several versions/configurations: print it once with the list of where.
  const grouped = new Map();
  for (const problem of problems) {
    const [where, ...rest] = problem.split(' ');
    const what = rest.join(' ');
    if (!grouped.has(what)) grouped.set(what, []);
    grouped.get(what).push(where);
  }
  for (const [what, wheres] of grouped) console.log(`         ${what}  [${wheres.join(', ')}]`);
}

const versionList = mermaidVersions.map((entry) => entry.version).join(', ');
console.log(`\n${manifest.length} cases on mermaid ${versionList} x ${Object.keys(mermaidConfigs).join('/')}: ` +
  `${counts.PASS} pass, ${counts.XFAIL} known failures, ${counts.FAIL} fail, ${counts.XPASS} unexpectedly pass`);
process.exitCode = failureCount > 0 ? 1 : 0;
