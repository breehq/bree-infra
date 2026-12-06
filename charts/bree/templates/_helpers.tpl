{{- define "bree.svc" -}}{{ .Release.Namespace }}.svc.cluster.local{{- end -}}
{{- define "bree.coreUrl" -}}http://bree-core.{{ include "bree.svc" . }}{{- end -}}
{{- define "bree.securePod" -}}
runAsNonRoot: true
runAsUser: 65532
runAsGroup: 65532
fsGroup: 65532
{{- end -}}
{{- define "bree.secureContainer" -}}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: true
capabilities: {drop: ["ALL"]}
{{- end -}}
