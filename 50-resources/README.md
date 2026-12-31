# 50-resources

> **외부 자료 및 첨부 파일.** 다운로드한 PDF, 이미지, 참고 링크 등.

## 구조

```
50-resources/
├── 원본/            # 가공 안 한 자료(로우데이터)를 그대로 모으는 곳
├── 디자인-레퍼런스/  # 좋은 화면을 모아 두고 꺼내 쓰는 서랍
├── 스킬-창고/        # 아직 안 켠 스킬 (꺼내는 법은 그 안 README)
├── attachments/  # 모든 비텍스트 파일 (PDF, 이미지, 영상 등) — 처음 넣을 때 만듭니다
└── ...
```

## 첨부파일 명명

```
[관련노트]_[설명].[확장자]

예:
customer-interview_slides.pdf
2026-04-workshop_notes.png
```

관련 노트가 명확하면 prefix로 연결. 그래야 나중에 `grep`으로 찾기 쉬움.

## vs 30-knowledge

- **50-resources**: 원본 저장소. 글은 `원본/`, PDF·이미지는 `attachments/`
- **30-knowledge**: 원본에서 추출한 지식/요약 (텍스트)

PDF를 다운로드했으면 → 50-resources에 저장 → 요약을 30-knowledge/00-wiki에 정리.
