--- /home/claude/srtla-output.cpp.orig	2026-12-16 15:19:19.775262625 +0000
+++ srtla-output.cpp	2026-12-16 15:19:19.833304296 +0000
@@ -410,6 +410,22 @@
 	if (data->pbkeylen != 16 && data->pbkeylen != 24 && data->pbkeylen != 32) data->pbkeylen = 16;
 }
 
+// Changing the bitrate of a running encoder is only safe on encoders that
+// support it.  Intel QSV fails with "Failed to reconfigure" (notably with
+// lookahead/B-frames enabled) and then aborts the whole output, so never touch
+// it while streaming.
+static bool encoder_allows_dynamic_update(obs_encoder_t *encoder)
+{
+	if (!encoder)
+		return false;
+	if (!(obs_encoder_get_caps(encoder) & OBS_ENCODER_CAP_DYN_BITRATE))
+		return false;
+	const char *id = obs_encoder_get_id(encoder);
+	if (id && strstr(id, "qsv"))
+		return false;
+	return true;
+}
+
 static void restore_shared_bitrate(SrtlaOutput *data)
 {
 	if (!data->output)
@@ -418,10 +434,12 @@
 	if (!data->bitrate_overridden)
 		return;
 	if (auto *encoder = obs_output_get_video_encoder(data->output)) {
-		if (auto *settings = obs_encoder_get_settings(encoder)) {
-			obs_data_set_int(settings, "bitrate", data->original_bitrate_kbps);
-			obs_encoder_update(encoder, settings);
-			obs_data_release(settings);
+		if (encoder_allows_dynamic_update(encoder)) {
+			if (auto *settings = obs_encoder_get_settings(encoder)) {
+				obs_data_set_int(settings, "bitrate", data->original_bitrate_kbps);
+				obs_encoder_update(encoder, settings);
+				obs_data_release(settings);
+			}
 		}
 	}
 	data->bitrate_overridden = false;
@@ -436,7 +454,8 @@
 		if (auto *settings = obs_encoder_get_settings(encoder)) {
 			if (!data->bitrate_overridden)
 				data->original_bitrate_kbps = static_cast<int>(obs_data_get_int(settings, "bitrate"));
-			if (!data->auto_bitrate.load()) {
+			if (!data->auto_bitrate.load() && encoder_allows_dynamic_update(encoder) &&
+			    obs_data_get_int(settings, "bitrate") != data->manual_bitrate_kbps.load()) {
 				obs_data_set_int(settings, "bitrate", data->manual_bitrate_kbps.load());
 				obs_encoder_update(encoder, settings);
 			}
@@ -497,7 +516,7 @@
 			if (!data->auto_bitrate.load())
 				continue;
 			if (auto *encoder = obs_output_get_video_encoder(data->output)) {
-				if (!(obs_encoder_get_caps(encoder) & OBS_ENCODER_CAP_DYN_BITRATE))
+				if (!encoder_allows_dynamic_update(encoder))
 					continue;
 				if (auto *settings = obs_encoder_get_settings(encoder)) {
 					const auto target_kbps = static_cast<int>(applied_bps / 1000);
