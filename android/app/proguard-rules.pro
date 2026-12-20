# Picked up by the Flutter Gradle plugin for release builds.

# Home screen widgets (docs/home_widgets.md): Glance tells widget types apart by
# class name (GlanceAppWidgetManager maps receiver -> widget class). Without this
# rule R8 merges the four HabittWidget subclasses into one class, so updateAll()
# on one widget drew it into every widget on the home screen.
-keep class com.shellz.habitt.widgets.** extends androidx.glance.appwidget.GlanceAppWidget { <init>(); }

# Up next's check (ToggleHabitAction): Glance stores the ActionCallback's class
# name in the tap's intent and creates it by reflection, so it must keep its
# name and no-argument constructor.
-keep class com.shellz.habitt.widgets.** implements androidx.glance.appwidget.action.ActionCallback { <init>(); }
