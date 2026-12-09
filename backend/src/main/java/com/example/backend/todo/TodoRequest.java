package com.example.backend.todo;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** 登録・更新リクエストの入力値 */
public record TodoRequest(
        @NotBlank(message = "タイトルは必須です")
        @Size(max = 100, message = "タイトルは100文字以内で入力してください")
        String title,

        @Size(max = 1000, message = "説明は1000文字以内で入力してください")
        String description,

        Boolean completed
) {
}
