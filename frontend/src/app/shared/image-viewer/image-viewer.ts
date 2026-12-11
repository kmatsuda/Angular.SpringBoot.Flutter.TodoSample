import { AfterViewInit, Component, ElementRef, computed, input, model, output, viewChild } from '@angular/core';

/**
 * 画像を大きく表示するダイアログ（モーダル）。
 * 画像が複数あれば「前へ」「次へ」（← → キー）で切り替える。閉じるボタン・Esc・画像の外側のクリックで閉じる。
 *
 * 使い方: @if で表示している間だけ置き、(closed) で消す。
 */
@Component({
  selector: 'app-image-viewer',
  templateUrl: './image-viewer.html',
  styleUrl: './image-viewer.css',
  host: { '(document:keydown)': 'onKeydown($event)' },
})
export class ImageViewer implements AfterViewInit {
  /** 画像の URL（表示順） */
  readonly urls = input.required<string[]>();
  /** 表示中の画像の位置（0 始まり） */
  readonly index = model(0);
  readonly title = input('画像');
  readonly closed = output<void>();

  private readonly dialog = viewChild.required<ElementRef<HTMLDialogElement>>('dialog');

  protected readonly current = computed(() => this.urls()[this.index()]);
  protected readonly hasPrev = computed(() => this.index() > 0);
  protected readonly hasNext = computed(() => this.index() < this.urls().length - 1);

  ngAfterViewInit(): void {
    // jsdom（単体テスト）には showModal が無い
    this.dialog().nativeElement.showModal?.();
  }

  protected prev(): void {
    if (this.hasPrev()) this.index.update((i) => i - 1);
  }

  protected next(): void {
    if (this.hasNext()) this.index.update((i) => i + 1);
  }

  protected close(): void {
    this.dialog().nativeElement.close?.();
    this.closed.emit();
  }

  /** 画像の外側（ダイアログ・画像の周り）をクリックしたら閉じる。画像やボタンのクリックでは閉じない */
  protected onBackdropClick(event: MouseEvent): void {
    if (event.target === event.currentTarget) this.close();
  }

  /** Esc はブラウザがダイアログを閉じるので、閉じたことを親に伝えるだけ */
  protected onCancel(event: Event): void {
    event.preventDefault();
    this.close();
  }

  protected onKeydown(event: KeyboardEvent): void {
    if (event.key === 'ArrowLeft') this.prev();
    if (event.key === 'ArrowRight') this.next();
  }
}
