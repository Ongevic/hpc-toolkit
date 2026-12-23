---
title: "Edit this site"
---

# Edit this site

Every page is a plain Markdown file in the `site/lessons` folder.

## Suggest a change

Open the page's file on [GitHub](https://github.com/Ongevic/hpc-toolkit/tree/main/site/lessons), press the pencil, change the text and send the pull request. You do not need to install anything.

## Add a page

1. Write `site/lessons/17-my-page.md`.
2. Add it to `site/SUMMARY.md`. That file is the menu.

```markdown
- [My page](lessons/17-my-page.md)
```

## Blocks you can use

A coloured note:

```markdown
> [!tip] A short title
> The text.
```

It can be `note`, `tip`, `important`, `warning` or `caution`.

A question with one right answer:

````markdown
```quiz
What does `pwd` show?
- [x] The folder you are in
- [ ] Your password
```
````

A drawing: write a `mermaid` flowchart in a code block.

## Build the site

The site is made with mdforge, a small site builder by the author:

```bash
python tools/build_site.py
```

This checks the links and writes the pages to `docs/`, which GitHub shows as the website. If you do not have mdforge, change only the Markdown and leave the building to the author.
