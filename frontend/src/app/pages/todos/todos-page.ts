import { Component, OnInit, inject, signal } from '@angular/core';
import { DatePipe } from '@angular/common';
import { HttpErrorResponse } from '@angular/common/http';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Todo, TodoRequest } from '../../todo/todo.model';
import { TodoService } from '../../todo/todo.service';
import { toErrorMessage } from '../../shared/http-error';
import { ImageViewer } from '../../shared/image-viewer/image-viewer';

/** TODO 画面（サインイン中ユーザーの TODO だけを表示・編集する） */
@Component({
  selector: 'app-todos-page',
  imports: [ReactiveFormsModule, DatePipe, ImageViewer],
  templateUrl: './todos-page.html',
  styleUrl: './todos-page.css',
})
export class TodosPage implements OnInit {
  private readonly todoService = inject(TodoService);
  private readonly fb = inject(FormBuilder);

  protected readonly todos = signal<Todo[]>([]);
  /** 編集中の TODO の id（null のときは新規登録モード） */
  protected readonly editingId = signal<number | null>(null);
  protected readonly errorMessage = signal<string | null>(null);
  protected readonly loading = signal(false);
  /** 拡大表示中の画像（null のときは閉じている） */
  protected readonly viewer = signal<{ title: string; urls: string[]; index: number } | null>(null);
  /** 読み込めなかった画像の URL（壊れた画像のアイコンを出す） */
  protected readonly brokenImages = signal<ReadonlySet<string>>(new Set());

  protected readonly form = this.fb.nonNullable.group({
    title: ['', [Validators.required, Validators.maxLength(100)]],
    description: ['', [Validators.maxLength(1000)]],
    completed: [false],
  });

  ngOnInit(): void {
    this.load();
  }

  /** Read: 一覧取得 */
  protected load(): void {
    this.loading.set(true);
    this.todoService.list().subscribe({
      next: (todos) => {
        this.todos.set(todos);
        this.loading.set(false);
      },
      error: (err) => this.handleError(err),
    });
  }

  /** Create / Update: フォーム送信 */
  protected save(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    const value = this.form.getRawValue();
    const request: TodoRequest = {
      title: value.title,
      description: value.description || null,
      completed: value.completed,
    };
    const id = this.editingId();
    const request$ = id === null ? this.todoService.create(request) : this.todoService.update(id, request);

    request$.subscribe({
      next: () => {
        this.cancelEdit();
        this.load();
      },
      error: (err) => this.handleError(err),
    });
  }

  protected startEdit(todo: Todo): void {
    this.editingId.set(todo.id);
    this.form.setValue({
      title: todo.title,
      description: todo.description ?? '',
      completed: todo.completed,
    });
  }

  protected cancelEdit(): void {
    this.editingId.set(null);
    this.form.reset();
    this.errorMessage.set(null);
  }

  /** Update: 完了チェックの切り替え */
  protected toggleCompleted(todo: Todo): void {
    this.todoService
      .update(todo.id, { title: todo.title, description: todo.description, completed: !todo.completed })
      .subscribe({
        next: () => this.load(),
        error: (err) => this.handleError(err),
      });
  }

  /** Delete: 削除 */
  protected remove(todo: Todo): void {
    if (!confirm(`「${todo.title}」を削除しますか？`)) {
      return;
    }
    this.todoService.delete(todo.id).subscribe({
      next: () => {
        if (this.editingId() === todo.id) {
          this.cancelEdit();
        }
        this.load();
      },
      error: (err) => this.handleError(err),
    });
  }

  protected imageUrl(todo: Todo, imageId: number): string {
    return this.todoService.imageUrl(todo.id, imageId);
  }

  /** サムネイルをクリック: その画像から拡大表示する */
  protected openImage(todo: Todo, index: number): void {
    this.viewer.set({
      title: `「${todo.title}」の画像`,
      urls: todo.imageIds.map((imageId) => this.imageUrl(todo, imageId)),
      index,
    });
  }

  protected closeImage(): void {
    this.viewer.set(null);
  }

  protected markBroken(url: string): void {
    this.brokenImages.update((set) => new Set(set).add(url));
  }

  private handleError(err: HttpErrorResponse): void {
    this.loading.set(false);
    this.errorMessage.set(toErrorMessage(err));
  }
}
