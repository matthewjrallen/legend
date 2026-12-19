#!/usr/bin/env python3
"""Write or extend a Sparkle feed without dropping the prior stable channel."""
import argparse
import datetime
import email.utils
import html
import pathlib
import re
import xml.etree.ElementTree as ET

SPARKLE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", SPARKLE)


def ns(tag):
    return f"{{{SPARKLE}}}{tag}"


def embed_release_notes(channel, notes_directory):
    for item in channel.findall("item"):
        version = item.findtext(ns("shortVersionString"), "")
        if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
            continue
        notes = notes_directory / f"{version}.md"
        if not notes.is_file():
            continue
        for tag in ("description", ns("releaseNotesLink")):
            for existing in item.findall(tag):
                item.remove(existing)
        # This small formatter covers the headings, paragraphs and lists in our notes.
        blocks = []
        for paragraph in notes.read_text(encoding="utf-8").strip().split("\n\n"):
            lines = [line for line in paragraph.splitlines() if line.strip()]
            if not lines:
                continue
            if all(line.startswith("- ") for line in lines):
                blocks.append("<ul>" + "".join(f"<li>{html.escape(line[2:])}</li>" for line in lines) + "</ul>")
            elif len(lines) == 1 and re.match(r"^#{1,6} ", lines[0]):
                blocks.append(f"<h2>{html.escape(lines[0].split(' ', 1)[1])}</h2>")
            else:
                blocks.append(f"<p>{html.escape(' '.join(lines))}</p>")
        ET.SubElement(item, "description").text = "\n".join(blocks)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--feed", type=pathlib.Path, required=True)
    parser.add_argument("--archive", type=pathlib.Path)
    parser.add_argument("--signature")
    parser.add_argument("--version")
    parser.add_argument("--build", type=int)
    parser.add_argument("--minimum")
    parser.add_argument("--repo")
    parser.add_argument("--tag")
    parser.add_argument("--prerelease", action="store_true")
    parser.add_argument("--notes-directory", type=pathlib.Path, required=True)
    parser.add_argument("--refresh-notes", action="store_true")
    args = parser.parse_args()
    if args.refresh_notes:
        root = ET.parse(args.feed).getroot()
        channel = root.find("channel")
        if channel is None:
            parser.error("Existing appcast has no channel")
        embed_release_notes(channel, args.notes_directory)
        write_feed(root, args.feed)
        return
    if any(getattr(args, field) is None for field in
           ("archive", "signature", "version", "build", "minimum", "repo", "tag")):
        parser.error("Publishing requires archive, signature, version, build, minimum, repo and tag")
    if not (args.notes_directory / f"{args.version}.md").is_file():
        parser.error("Missing release notes")
    if not re.fullmatch(r"[A-Za-z0-9+/]{86}==", args.signature):
        parser.error("Invalid Sparkle signature")
    if args.feed.exists():
        root = ET.parse(args.feed).getroot()
        channel = root.find("channel")
        if channel is None:
            parser.error("Existing appcast has no channel")
    else:
        root = ET.Element("rss", version="2.0")
        channel = ET.SubElement(root, "channel")
        ET.SubElement(channel, "title").text = "Legend Updates"
        ET.SubElement(channel, "link").text = f"https://github.com/{args.repo}"
    for old in list(channel.findall("item")):
        build = int(old.findtext(ns("version"), "0"))
        if build > args.build:
            parser.error("Build number must increase")
        if build == args.build:
            parser.error("This build number already exists")
    item = ET.Element("item")
    ET.SubElement(item, "title").text = f"Legend {args.version}"
    ET.SubElement(item, "pubDate").text = email.utils.format_datetime(datetime.datetime.now(datetime.timezone.utc))
    ET.SubElement(item, ns("version")).text = str(args.build)
    ET.SubElement(item, ns("shortVersionString")).text = args.version
    ET.SubElement(item, ns("minimumSystemVersion")).text = args.minimum
    if args.prerelease:
        ET.SubElement(item, ns("channel")).text = "prerelease"
    ET.SubElement(item, "enclosure", {
        "url": f"https://github.com/{args.repo}/releases/download/{args.tag}/{args.archive.name}",
        ns("edSignature"): args.signature,
        "length": str(args.archive.stat().st_size),
        "type": "application/octet-stream",
    })
    channel.insert(min(2, len(channel)), item)
    embed_release_notes(channel, args.notes_directory)
    write_feed(root, args.feed)


def write_feed(root, path):
    ET.indent(root, space="  ")
    ET.ElementTree(root).write(path, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    main()
