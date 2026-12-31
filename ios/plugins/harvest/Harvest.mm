// Avisos de cosecha y de energía en iPhone. No expone nada a Godot: notice.gd deja dos archivos en user://
// (Documents) y esto los lee.
//   notices.ask    el jugador ya regó o despejó: es momento de pedir permiso
//   notices.json   [{"at": segundos, "title": "...", "text": "..."}] escrito al salir del juego
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>

static NSString *document(NSString *name) {
	NSString *folder = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
	return [folder stringByAppendingPathComponent:name];
}

static void ask(NSTimer *timer) {
	if ([NSFileManager.defaultManager fileExistsAtPath:document(@"notices.ask")]) {
		[timer invalidate];
		// iOS solo muestra la pregunta la primera vez.
		[UNUserNotificationCenter.currentNotificationCenter requestAuthorizationWithOptions:UNAuthorizationOptionAlert | UNAuthorizationOptionSound
				completionHandler:^(BOOL granted, NSError *error) {}];
	}
}

static void schedule() {
	NSData *data = [NSData dataWithContentsOfFile:document(@"notices.json")];
	// Un plan sirve una sola vez: si el juego no deja otro, no se repite el anterior.
	[NSFileManager.defaultManager removeItemAtPath:document(@"notices.json") error:nil];
	NSArray *plan = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
	if (![plan isKindOfClass:NSArray.class]) {
		return;
	}
	int id = 0;
	for (NSDictionary *notice in plan) {
		NSTimeInterval wait = [notice[@"at"] doubleValue] - NSDate.date.timeIntervalSince1970;
		UNMutableNotificationContent *content = [UNMutableNotificationContent new];
		content.title = notice[@"title"];
		content.body = notice[@"text"];
		content.sound = UNNotificationSound.defaultSound;
		UNNotificationTrigger *when = [UNTimeIntervalNotificationTrigger triggerWithTimeInterval:MAX(1, wait) repeats:NO];
		NSString *name = [NSString stringWithFormat:@"cosecha-%d", id++];
		[UNUserNotificationCenter.currentNotificationCenter addNotificationRequest:[UNNotificationRequest requestWithIdentifier:name content:content trigger:when]
				withCompletionHandler:nil];
	}
}

static void clear() {
	[UNUserNotificationCenter.currentNotificationCenter removeAllPendingNotificationRequests];
	[UNUserNotificationCenter.currentNotificationCenter removeAllDeliveredNotifications];
}

void harvest_init() {
	clear();
	NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
	[center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { clear(); }];
	[center addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
		// Godot escribe el plan al recibir este mismo aviso; se le da un momento.
		UIApplication *app = UIApplication.sharedApplication;
		__block UIBackgroundTaskIdentifier task = [app beginBackgroundTaskWithExpirationHandler:^{ [app endBackgroundTask:task]; }];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
			if (app.applicationState == UIApplicationStateBackground) {
				schedule();
			}
			[app endBackgroundTask:task];
		});
	}];
	dispatch_async(dispatch_get_main_queue(), ^{
		[NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *timer) { ask(timer); }];
	});
}

void harvest_deinit() {}
