package com.example.backend.todo;

import com.example.backend.common.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;

/** TODO の画像の追加・取得・削除。すべての操作はサインイン中ユーザーの TODO に限定する */
@Service
@Transactional
public class TodoImageService {

    /** 1 つの TODO に添付できる画像の数 */
    public static final int MAX_IMAGES = 3;

    private final TodoImageRepository images;
    private final TodoService todos;

    public TodoImageService(TodoImageRepository images, TodoService todos) {
        this.images = images;
        this.todos = todos;
    }

    public TodoImage add(Long userId, Long todoId, MultipartFile file) {
        todos.findById(userId, todoId);  // 自分の TODO でなければ 404
        if (images.countByTodoId(todoId) >= MAX_IMAGES) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "画像は 1 つの TODO に " + MAX_IMAGES + " 枚まで添付できます");
        }
        byte[] data;
        try {
            data = file.getBytes();
        } catch (IOException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "画像を読み取れませんでした");
        }
        String contentType = detectImageType(data);
        if (contentType == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "JPEG・PNG・HEIC・WebP・GIF の画像を選んでください");
        }
        return images.save(new TodoImage(todoId, userId, contentType, data));
    }

    @Transactional(readOnly = true)
    public TodoImage get(Long userId, Long todoId, Long imageId) {
        return images.findByIdAndTodoIdAndUserId(imageId, todoId, userId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "画像が見つかりません"));
    }

    public void delete(Long userId, Long todoId, Long imageId) {
        if (images.deleteOne(imageId, todoId, userId) == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "画像が見つかりません");
        }
    }

    /**
     * 先頭のバイト列から画像の種類を判定する。画像でなければ null。
     * 送信側の Content-Type をそのまま返すと HTML などを画像として保存・配信できてしまうため、中身で確かめる。
     */
    static String detectImageType(byte[] d) {
        if (startsWith(d, 0, 0xFF, 0xD8, 0xFF)) return "image/jpeg";
        if (startsWith(d, 0, 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A)) return "image/png";
        if (startsWith(d, 0, 'G', 'I', 'F', '8')) return "image/gif";
        if (startsWith(d, 0, 'R', 'I', 'F', 'F') && startsWith(d, 8, 'W', 'E', 'B', 'P')) return "image/webp";
        // HEIC / HEIF: 4 バイト目から "ftyp" + ブランド
        if (startsWith(d, 4, 'f', 't', 'y', 'p') && d.length >= 12) {
            String brand = new String(Arrays.copyOfRange(d, 8, 12), StandardCharsets.US_ASCII);
            if (brand.matches("heic|heix|hevc|hevx|heim|heis|mif1|msf1")) return "image/heic";
        }
        return null;
    }

    private static boolean startsWith(byte[] data, int offset, int... prefix) {
        if (data.length < offset + prefix.length) return false;
        for (int i = 0; i < prefix.length; i++) {
            if ((data[offset + i] & 0xFF) != prefix[i]) return false;
        }
        return true;
    }
}
