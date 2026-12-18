/*
 * AptikGtk.vala
 *
 * Copyright 2012-2018 Tony George <teejeetech@gmail.com>
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston,
 * MA 02110-1301, USA.
 *
 *
 */

using GLib;
using Gtk;
using Gee;
using Json;

using TeeJee.Logging;
using TeeJee.FileSystem;
using TeeJee.JsonHelper;
using TeeJee.ProcessHelper;
using TeeJee.GtkHelper;
using TeeJee.System;
using TeeJee.Misc;

public Main App;
public const string AppName = "Timeshift-gtk";
public const string AppShortName = "timeshift";
public const string AppVersion = Constants.VERSION;
public const string AppAuthor = "Tony George";
public const string AppAuthorEmail = "teejeetech@gmail.com";

const string GETTEXT_PACKAGE = "";
const string LOCALE_DIR = "/usr/share/locale";

extern void exit(int exit_code);

public class AppGtk : GLib.Object {

	public static int main (string[] args) {
		
		set_locale();
		
		if (args.length > 1) {
			switch (args[1].down()) {
				case "--help":
				case "--h":
				case "-h":
					stdout.printf (help_message ());
					return 0;

				case "--version":
					stdout.printf (version_message ());
					return 0;
			}
		}

		Main.setup_env();

		Gtk.init(ref args);

		GTK_INITIALIZED = true;

		init_tmp();

		check_if_admin();

		apply_user_appearance();

		App = new Main(args, true);
		parse_arguments(args);
		App.initialize();
		start_application();

		App.exit_app();

		return 0;
	}

	// on Wayland there is no XSETTINGS, so as root GTK would use root's theme, icons and fonts instead of the user's
	private static void apply_user_appearance() {

		if (Gdk.Display.get_default().get_type().name() != "GdkWaylandDisplay") {
			return;
		}

		int uid = get_user_id();
		string? user = (uid > 0) ? get_username_from_uid(uid) : null;
		if (user == null) {
			return;
		}

		string std_out;
		string cmd = "runuser -u %s -- env XDG_RUNTIME_DIR=/run/user/%d gsettings list-recursively org.gnome.desktop.interface".printf(user, uid);
		if (exec_sync(cmd, out std_out, null) != 0) {
			return;
		}

		var settings = Gtk.Settings.get_default();

		// lines look like: org.gnome.desktop.interface font-name 'Noto Sans 12'
		foreach (string line in std_out.split("\n")) {
			string[] parts = line.split(" ", 3);
			if (parts.length != 3) {
				continue;
			}
			try {
				Variant v = Variant.parse(null, parts[2]);
				switch (parts[1]) {
					case "gtk-theme": settings.gtk_theme_name = v.get_string(); break;
					case "icon-theme": settings.gtk_icon_theme_name = v.get_string(); break;
					case "cursor-theme": settings.gtk_cursor_theme_name = v.get_string(); break;
					case "cursor-size": settings.gtk_cursor_theme_size = v.get_int32(); break;
					case "font-name": settings.gtk_font_name = v.get_string(); break;
					case "color-scheme": settings.gtk_application_prefer_dark_theme = (v.get_string() == "prefer-dark"); break;
				}
			}
			catch (VariantParseError e) {}
		}
	}

	private static void set_locale() {
		
		log_debug("setting locale...");
		Intl.setlocale(GLib.LocaleCategory.MESSAGES, "timeshift");
		Intl.textdomain(GETTEXT_PACKAGE);
		Intl.bind_textdomain_codeset(GETTEXT_PACKAGE, "utf-8");
		Intl.bindtextdomain(GETTEXT_PACKAGE, LOCALE_DIR);
	}

	public static bool parse_arguments(string[] args) {
		
		//parse options
		for (int k = 1; k < args.length; k++) // Oth arg is app path
		{
			switch (args[k].down()) {
			case "--debug":
				LOG_DEBUG = true;
				break;
			default:
				//unknown option - show help and exit
				log_error(_("Unknown option") + ": %s".printf(args[k]));
				log_msg(help_message());
				App.exit_app(1);
				return false;
			}
		}

		return true;
	}

	private static string version_message (){
		string msg = "%s %s\n".printf( AppName, AppVersion);
		return msg;
	}

	public static string help_message() {
		
		string msg = "\n%s v%s by Tony George (%s)\n".printf(AppName, AppVersion, AppAuthorEmail);
		msg += "\n";
		msg += _("Syntax") + ": timeshift-gtk [options]\n";
		msg += "\n";
		msg += _("Options") + ":\n";
		msg += "\n";
		msg += "  --debug      " + _("Print debug information") + "\n";
		msg += "  --h[elp]     " + _("Show all options") + "\n";
		msg += "  --version    " + _("Print version number") + "\n";
		msg += "\n\n";
		msg += "\n%s\n".printf(_("Run 'timeshift' for the command-line version of this tool"));
		return msg;
	}

	public static void check_if_admin(){
		
		if (!user_is_admin()){
			
			var msg = _("Admin access is required to backup and restore system files.") + "\n";
			msg += _("Please re-run the application as admin (using 'sudo' or 'su')");

			log_error(msg);

			string title = _("Admin Access Required");
			gtk_messagebox(title, msg, null, true);

			exit(1);
		}
	}

	public static void start_application(){
		
		// show main window
		var window = new MainWindow ();
		window.destroy.connect(Gtk.main_quit);
		window.show_all();

		// start event loop
		Gtk.main();
	}
}

