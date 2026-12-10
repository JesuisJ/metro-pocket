/*
 * clipbridge — makes the VNC clipboard (x11vnc) and GTK4 understand each other (TASK 009-B).
 *
 * Problem measured on Ubuntu 24.04 / x11vnc 0.9.16:
 *  - x11vnc offers what a VNC viewer pasted only as raw bytes (targets TARGETS + STRING) and returns the same
 *    bytes even when asked for UTF8_STRING. GTK4 asks for UTF-8, so a Latin-1 "é" (one byte 0xE9) is invalid
 *    UTF-8 and the whole paste is dropped.
 *  - The VNC standard says clipboard text is Latin-1, but many viewers send UTF-8 anyway; which one the macOS
 *    Screen Sharing app sends is not documented.
 * What this does:
 *  - When x11vnc owns CLIPBOARD (text came from the viewer), read its bytes, keep them if they are valid UTF-8,
 *    otherwise convert Latin-1 → UTF-8, then own CLIPBOARD and serve proper UTF8_STRING / STRING / TARGETS.
 *  - It learns the viewer's encoding from that text (only when it contains non-ASCII characters).
 *  - When a Linux app copies text, take it over as well: GTK 4.14 serves STRING wrongly (UTF-8 encoded twice,
 *    "é" → "Ã©") and x11vnc only asks for STRING. We serve STRING as Latin-1 (the VNC standard; characters
 *    outside Latin-1 become '?') or as UTF-8 bytes once the viewer was seen sending UTF-8.
 * Privacy: no log at all (the review diagnostics log was switched off after TASK 009-B); the clipboard text is
 * only held in memory, as long as it is the current clipboard.
 */
#include <X11/Xatom.h>
#include <X11/Xlib.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/select.h>
#include <time.h>

static Display *dpy;
static Window win;
static Atom A_CLIPBOARD, A_TARGETS, A_UTF8, A_TEXT, A_PLAIN_UTF8, A_PLAIN, A_PROP, A_TIMESTAMP;
static char *text;      /* current clipboard text, UTF-8, when we own CLIPBOARD */
static int owned;
static int viewer_utf8 = -1; /* -1 unknown, 0 Latin-1, 1 UTF-8 */
static Time own_time;
static FILE *logf;
static Window last_owner; /* only look again when the owner changes */

static void logmsg(const char *fmt, ...) {
    if (!logf) return;
    time_t t = time(NULL);
    char ts[16];
    strftime(ts, sizeof ts, "%H:%M:%S", localtime(&t));
    fprintf(logf, "%s ", ts);
    va_list ap;
    va_start(ap, fmt);
    vfprintf(logf, fmt, ap);
    va_end(ap);
    fputc('\n', logf);
    fflush(logf);
}

static int valid_utf8(const unsigned char *s, size_t n, int *non_ascii) {
    *non_ascii = 0;
    for (size_t i = 0; i < n;) {
        unsigned char c = s[i];
        size_t len = c < 0x80 ? 1 : (c >> 5) == 6 ? 2 : (c >> 4) == 14 ? 3 : (c >> 3) == 30 ? 4 : 0;
        if (!len || i + len > n) return 0;
        if (c < 0x80) { i++; continue; }
        if (len == 2 && c < 0xC2) return 0; /* overlong */
        for (size_t k = 1; k < len; k++)
            if ((s[i + k] & 0xC0) != 0x80) return 0;
        *non_ascii = 1;
        i += len;
    }
    return 1;
}

static char *latin1_to_utf8(const unsigned char *s, size_t n) {
    char *out = malloc(n * 2 + 1), *p = out;
    for (size_t i = 0; i < n; i++) {
        if (s[i] < 0x80) *p++ = (char)s[i];
        else { *p++ = (char)(0xC0 | (s[i] >> 6)); *p++ = (char)(0x80 | (s[i] & 0x3F)); }
    }
    *p = 0;
    return out;
}

/* UTF-8 → Latin-1; characters outside Latin-1 become '?'. */
static char *utf8_to_latin1(const char *s, size_t *outlen) {
    const unsigned char *u = (const unsigned char *)s;
    char *out = malloc(strlen(s) + 1), *p = out;
    while (*u) {
        unsigned cp; int len;
        if (*u < 0x80) { cp = *u; len = 1; }
        else if ((*u >> 5) == 6) { cp = ((u[0] & 0x1F) << 6) | (u[1] & 0x3F); len = 2; }
        else if ((*u >> 4) == 14) { cp = 0x10000; len = 3; }
        else { cp = 0x10000; len = 4; }
        *p++ = cp < 0x100 ? (char)cp : '?';
        u += len;
    }
    *outlen = (size_t)(p - out);
    return out;
}

/* Ask the owner for one target; returns malloc'd bytes (property type in *type), or NULL. */
static unsigned char *fetch(Atom target, unsigned long *n, Atom *type) {
    XDeleteProperty(dpy, win, A_PROP);
    XConvertSelection(dpy, A_CLIPBOARD, target, A_PROP, win, CurrentTime);
    XFlush(dpy);
    for (int i = 0; i < 300; i++) { /* up to 3 s: x11vnc answers from its own loop, not at once */
        XEvent e;
        if (XCheckTypedWindowEvent(dpy, win, SelectionNotify, &e)) {
            if (e.xselection.property == None) return NULL;
            int fmt; unsigned long after; unsigned char *data = NULL;
            if (XGetWindowProperty(dpy, win, A_PROP, 0, 1 << 20, True, AnyPropertyType, type, &fmt, n, &after,
                                   &data) != Success)
                return NULL;
            return data;
        }
        struct timespec ts = {0, 10000000};
        nanosleep(&ts, NULL);
    }
    return NULL;
}

static int has_target(Atom want) {
    unsigned long n; Atom type;
    unsigned char *d = fetch(A_TARGETS, &n, &type);
    int found = 0;
    if (d) {
        for (unsigned long i = 0; i < n; i++) if (((Atom *)d)[i] == want) found = 1;
        XFree(d);
    }
    return found;
}

static void take(char *utf8, const char *from) {
    free(text);
    text = utf8;
    own_time = CurrentTime;
    XSetSelectionOwner(dpy, A_CLIPBOARD, win, CurrentTime);
    owned = XGetSelectionOwner(dpy, A_CLIPBOARD) == win;
    last_owner = None; /* the next owner, even the same window again, is new text */
    logmsg("own CLIPBOARD (%s, %zu UTF-8 bytes): %s", from, strlen(text), owned ? "ok" : "FAILED");
}

/* Somebody else owns CLIPBOARD: decide whether to bridge it. */
static void check_owner(void) {
    Window owner = XGetSelectionOwner(dpy, A_CLIPBOARD);
    if (owner == None || owner == win || owner == last_owner) return;
    last_owner = owner;
    if (!has_target(A_UTF8)) {
        /* Text from the VNC viewer (x11vnc offers only STRING). */
        unsigned long n; Atom type;
        unsigned char *d = fetch(XA_STRING, &n, &type);
        if (!d) { logmsg("viewer text: could not read"); return; }
        int non_ascii;
        char *utf8;
        if (valid_utf8(d, n, &non_ascii)) {
            utf8 = strndup((char *)d, n);
            if (non_ascii) viewer_utf8 = 1;
            logmsg("viewer text: %lu bytes, %s", n, non_ascii ? "UTF-8 with accents" : "ASCII only");
        } else {
            utf8 = latin1_to_utf8(d, n);
            viewer_utf8 = 0;
            logmsg("viewer text: %lu bytes, Latin-1 (converted to UTF-8)", n);
        }
        XFree(d);
        take(utf8, "from VNC viewer");
    } else {
        /* Text copied in a Linux app. GTK 4.14 serves its STRING target wrongly (UTF-8 encoded twice:
         * "é" → "Ã©"), and x11vnc only asks for STRING, so take the UTF-8 text and serve STRING ourselves. */
        unsigned long n; Atom type;
        unsigned char *d = fetch(A_UTF8, &n, &type);
        if (!d) return;
        char *utf8 = strndup((char *)d, n);
        XFree(d);
        take(utf8, viewer_utf8 == 1 ? "from Linux app, viewer uses UTF-8" : "from Linux app, viewer Latin-1/unknown");
    }
}

static void answer(XSelectionRequestEvent *r) {
    XSelectionEvent ev = {.type = SelectionNotify, .display = r->display, .requestor = r->requestor,
                          .selection = r->selection, .target = r->target, .time = r->time,
                          .property = r->property ? r->property : r->target};
    if (!text || r->selection != A_CLIPBOARD) {
        ev.property = None;
    } else if (r->target == A_TARGETS) {
        Atom t[] = {A_TARGETS, A_TIMESTAMP, A_UTF8, A_PLAIN_UTF8, XA_STRING, A_TEXT, A_PLAIN};
        XChangeProperty(dpy, r->requestor, ev.property, XA_ATOM, 32, PropModeReplace, (unsigned char *)t, 7);
    } else if (r->target == A_TIMESTAMP) {
        long ts = (long)own_time;
        XChangeProperty(dpy, r->requestor, ev.property, XA_INTEGER, 32, PropModeReplace, (unsigned char *)&ts, 1);
    } else if (r->target == A_UTF8 || r->target == A_PLAIN_UTF8) {
        XChangeProperty(dpy, r->requestor, ev.property, r->target, 8, PropModeReplace, (unsigned char *)text,
                        (int)strlen(text));
    } else if (r->target == XA_STRING || r->target == A_TEXT || r->target == A_PLAIN) {
        if (viewer_utf8 == 1) {
            XChangeProperty(dpy, r->requestor, ev.property, XA_STRING, 8, PropModeReplace, (unsigned char *)text,
                            (int)strlen(text));
        } else {
            size_t n;
            char *l1 = utf8_to_latin1(text, &n);
            XChangeProperty(dpy, r->requestor, ev.property, XA_STRING, 8, PropModeReplace, (unsigned char *)l1, (int)n);
            free(l1);
        }
    } else {
        ev.property = None;
    }
    XSendEvent(dpy, r->requestor, False, 0, (XEvent *)&ev);
    XFlush(dpy);
}

int main(void) {
    dpy = XOpenDisplay(NULL);
    if (!dpy) { fprintf(stderr, "clipbridge: cannot open display\n"); return 1; }
    /* No log file: the review diagnostics were switched off after TASK 009-B (logf stays NULL). */
    win = XCreateSimpleWindow(dpy, DefaultRootWindow(dpy), 0, 0, 1, 1, 0, 0, 0);
    A_CLIPBOARD = XInternAtom(dpy, "CLIPBOARD", False);
    A_TARGETS = XInternAtom(dpy, "TARGETS", False);
    A_TIMESTAMP = XInternAtom(dpy, "TIMESTAMP", False);
    A_UTF8 = XInternAtom(dpy, "UTF8_STRING", False);
    A_TEXT = XInternAtom(dpy, "TEXT", False);
    A_PLAIN_UTF8 = XInternAtom(dpy, "text/plain;charset=utf-8", False);
    A_PLAIN = XInternAtom(dpy, "text/plain", False);
    A_PROP = XInternAtom(dpy, "MP_CLIPBRIDGE", False);
    logmsg("clipbridge started");
    int fd = ConnectionNumber(dpy);
    for (;;) {
        while (XPending(dpy)) {
            XEvent e;
            XNextEvent(dpy, &e);
            if (e.type == SelectionRequest) answer(&e.xselectionrequest);
            else if (e.type == SelectionClear && e.xselectionclear.selection == A_CLIPBOARD) owned = 0;
        }
        if (!owned) check_owner();
        fd_set fds;
        FD_ZERO(&fds);
        FD_SET(fd, &fds);
        struct timeval tv = {0, 250000};
        select(fd + 1, &fds, NULL, NULL, &tv);
    }
}
