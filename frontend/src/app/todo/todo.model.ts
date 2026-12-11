/** バックエンドから返される TODO */
export interface Todo {
  id: number;
  title: string;
  description: string | null;
  completed: boolean;
  createdAt: string;
  updatedAt: string;
  /** 添付画像の id（古い順） */
  imageIds: number[];
}

/** 登録・更新時に送信する内容 */
export interface TodoRequest {
  title: string;
  description: string | null;
  completed: boolean;
}
