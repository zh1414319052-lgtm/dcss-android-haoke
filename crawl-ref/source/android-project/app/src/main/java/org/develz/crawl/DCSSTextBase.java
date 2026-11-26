package org.develz.crawl;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.util.Log;
import android.widget.EditText;
import android.widget.TextView;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.appcompat.app.AppCompatActivity;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.io.OutputStreamWriter;
import java.nio.charset.StandardCharsets;

public abstract class DCSSTextBase extends AppCompatActivity {

    private TextView textToDownload;

    @Override
    protected void attachBaseContext(Context newBase) {
        super.attachBaseContext(LocaleHelper.wrap(newBase));
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
    }

    private static String readAllUtf8(InputStream in) throws IOException {
        StringBuilder sb = new StringBuilder();
        try (BufferedReader reader = new BufferedReader(
                new InputStreamReader(in, StandardCharsets.UTF_8))) {
            char[] buf = new char[4096];
            int n;
            while ((n = reader.read(buf)) != -1) {
                sb.append(buf, 0, n);
            }
        }
        return sb.toString();
    }

    // Load the file safely as UTF-8 without NUL padding or truncation
    protected boolean openFile(File file, TextView text) {
        try (FileInputStream fis = new FileInputStream(file)) {
            Log.i(DCSSLauncher.TAG, "Opening file: " + file.getAbsolutePath());
            text.setText(readAllUtf8(fis));
            return true;
        } catch (IOException e) {
            Log.e(DCSSLauncher.TAG, "Can't open file: " + e.getMessage());
            return false;
        }
    }

    // Save the file safely as UTF-8
    protected boolean saveFile(File file, EditText text) {
        try (OutputStreamWriter writer = new OutputStreamWriter(
                new FileOutputStream(file), StandardCharsets.UTF_8)) {
            Log.i(DCSSLauncher.TAG, "Saving file: " + file.getAbsolutePath());
            CharSequence buffer = text.getText();
            writer.append(buffer != null ? buffer : "");
            return true;
        } catch (IOException e) {
            Log.e(DCSSLauncher.TAG, "Can't save file: " + e.getMessage());
            return false;
        }
    }

    // Load the asset safely as UTF-8 and always close the stream
    protected boolean openAsset(String asset, TextView text) {
        try (InputStream inputStream = getAssets().open(asset)) {
            Log.i(DCSSLauncher.TAG, "Opening asset: " + asset);
            text.setText(readAllUtf8(inputStream));
            return true;
        } catch (IOException e) {
            Log.e(DCSSLauncher.TAG, "Can't open asset: " + e.getMessage());
            return false;
        }
    }

    // Download the file
    // Actually show a file picker to save the file
    protected void downloadFile(TextView text, String fileName) {
        Log.i(DCSSLauncher.TAG, "Downloading file: " + fileName);
        textToDownload = text;
        Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("text/plain");
        intent.putExtra(Intent.EXTRA_TITLE, fileName);
        downloadActivityResultLauncher.launch(intent);
    }

    // Handling the download
    // Save the file in the destination chosen by the user
    ActivityResultLauncher<Intent> downloadActivityResultLauncher = registerForActivityResult(
        new ActivityResultContracts.StartActivityForResult(),
        result -> {
            if (result.getResultCode() == Activity.RESULT_OK) {
                Intent resultData = result.getData();
                if (resultData != null && resultData.getData() != null && textToDownload != null) {
                    Uri uri = resultData.getData();
                    Log.i(DCSSLauncher.TAG, "Destination: " + uri.toString());
                    try (OutputStream outputStream = getContentResolver().openOutputStream(uri)) {
                        if (outputStream == null) {
                            onDownloadError();
                            return;
                        }
                        try (OutputStreamWriter writer = new OutputStreamWriter(
                                outputStream, StandardCharsets.UTF_8)) {
                            CharSequence content = textToDownload.getText();
                            writer.append(content != null ? content : "");
                        }
                        onDownloadOk();
                    } catch (IOException | SecurityException e) {
                        Log.e(DCSSLauncher.TAG, "Can't download file: " + e.getMessage());
                        onDownloadError();
                    }
                }
            }
        });

    // Overridden by children to show download results
    protected abstract void onDownloadOk();
    protected abstract void onDownloadError();

    // Close the activity without saving
    protected void close() {
        finish();
    }

}
