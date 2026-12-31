package com.anyelopetit.tinyacres;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.Build;

/**
 * Avisos de cosecha y de energía. notice.gd llama a schedule y clear; Android despierta a onReceive a su hora.
 * Usa alarmas inexactas para no pedir otro permiso: el aviso puede llegar unos minutos tarde.
 * Un reinicio del teléfono las borra y se vuelven a programar al salir del juego.
 */
public class Harvest extends BroadcastReceiver {
	private static final String CHANNEL = "cosechas";
	private static final int FLAGS = PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE;

	private static PendingIntent alarm(Context context, int id, Intent intent) {
		return PendingIntent.getBroadcast(context, id, intent, FLAGS);
	}

	public static void schedule(Context context, int id, long seconds, String title, String text) {
		Intent intent = new Intent(context, Harvest.class).putExtra("id", id).putExtra("title", title).putExtra("text", text);
		AlarmManager alarms = context.getSystemService(AlarmManager.class);
		long at = seconds * 1000;
		if (at - System.currentTimeMillis() < 30 * 60000) {
			alarms.setWindow(AlarmManager.RTC_WAKEUP, at, 60000, alarm(context, id, intent));
		} else {
			// Con el teléfono en reposo las alarmas normales esperan; esta no.
			alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm(context, id, intent));
		}
	}

	/** Quita las alarmas y los avisos ya mostrados. */
	public static void clear(Context context, int count) {
		AlarmManager alarms = context.getSystemService(AlarmManager.class);
		for (int id = 0; id < count; id++) {
			alarms.cancel(alarm(context, id, new Intent(context, Harvest.class)));
		}
		context.getSystemService(NotificationManager.class).cancelAll();
	}

	@Override
	public void onReceive(Context context, Intent intent) {
		NotificationManager notices = context.getSystemService(NotificationManager.class);
		Notification.Builder notice;
		if (Build.VERSION.SDK_INT >= 26) {
			notices.createNotificationChannel(new NotificationChannel(CHANNEL, "Avisos de la finca", NotificationManager.IMPORTANCE_DEFAULT));
			notice = new Notification.Builder(context, CHANNEL);
		} else {
			notice = new Notification.Builder(context);
		}
		int id = intent.getIntExtra("id", 0);
		Intent open = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
		notices.notify(id, notice
				.setSmallIcon(context.getApplicationInfo().icon)
				.setContentTitle(intent.getStringExtra("title"))
				.setContentText(intent.getStringExtra("text"))
				.setContentIntent(PendingIntent.getActivity(context, 0, open, FLAGS))
				.setAutoCancel(true)
				.build());
	}
}
