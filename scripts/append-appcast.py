#!/usr/bin/env python3
"""Write or extend a Sparkle feed without dropping the prior stable channel."""
import argparse
import datetime
import email.utils
import pathlib
import re
import xml.etree.ElementTree as ET

SPARKLE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", SPARKLE)


def ns(tag):
    return f"{{{SPARKLE}}}{tag}"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--feed", type=pathlib.Path, required=True)
    parser.add_argument("--archive", type=pathlib.Path, required=True)
    parser.add_argument("--signature", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", type=int, required=True)
    parser.add_argument("--minimum", required=True)
    parser.add_argument("--repo", required=True)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--prerelease", action="store_true")
    args = parser.parse_args()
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
    ET.SubElement(item, ns("releaseNotesLink")).text = f"https://github.com/{args.repo}/releases/tag/{args.tag}"
    ET.SubElement(item, "enclosure", {
        "url": f"https://github.com/{args.repo}/releases/download/{args.tag}/{args.archive.name}",
        ns("edSignature"): args.signature,
        "length": str(args.archive.stat().st_size),
        "type": "application/octet-stream",
    })
    channel.insert(min(2, len(channel)), item)
    ET.indent(root, space="  ")
    ET.ElementTree(root).write(args.feed, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    main()
